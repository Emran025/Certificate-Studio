import 'dart:convert';
import 'dart:isolate';

import 'package:certificate_crypto/certificate_crypto.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../../../core/files/certificate_artifact_store.dart';
import '../../../../core/security/keys/institution_key_manager.dart';
import '../../../../shared/utils/field_identifier.dart';
import '../../../templates/data/services/template_image_dimensions.dart';
import '../../domain/utils/certificate_field_layer_order.dart';
import 'template_bytes.dart';
import 'certificate_artifact_renderer.dart';
import 'certificate_pdf_render_worker.dart';

typedef CertificateCanvasCapture =
    Future<List<int>> Function({
      required Map<String, dynamic> values,
      required List<Map<String, Object?>> fields,
      required Map<String, dynamic> record,
      required List<int>? templateBytes,
      required Map<String, Object?> template,
      required Map<String, List<int>> fontBytesByFamily,
    });

class CertificateGenerationResult {
  const CertificateGenerationResult({
    required this.jobId,
    required this.status,
    required this.total,
    required this.generated,
    required this.failed,
    required this.errors,
  });
  final String jobId;
  final String status;
  final int total;
  final int generated;
  final int failed;
  final List<String> errors;
}

/// Generates signed certificate metadata plus portable PDF and high-resolution PNG artifacts.
abstract interface class CertificateGenerationServiceContract {
  Future<CertificateGenerationResult> generate({
    required String projectId,
    required String institutionId,
    bool regenerateAll = false,
    void Function(int completed, int total)? onProgress,
  });
}

class CertificateGenerationService
    implements CertificateGenerationServiceContract {
  CertificateGenerationService(
    this.database,
    this.keyStorage, {
    CertificateArtifactStore? artifactStore,
    this.canvasCapture,
  }) : artifactStore =
           artifactStore ?? SharedPreferencesCertificateArtifactStore();
  final AppDatabase database;
  final KeyStorage keyStorage;
  final CertificateArtifactStore artifactStore;
  final CertificateCanvasCapture? canvasCapture;
  Future<List<int>>? _arabicFontBytes;
  Future<List<int>>? _arabicBoldFontBytes;
  final Map<String, Future<List<int>?>> _templateBytesCache = {};
  Future<Map<String, List<int>>>? _projectFontBytes;
  PdfRenderWorker? _pdfWorker;

  @override
  Future<CertificateGenerationResult> generate({
    required String projectId,
    required String institutionId,
    bool regenerateAll = false,
    void Function(int completed, int total)? onProgress,
  }) async {
    final allRecords = await database.query(
      DatabaseTables.records,
      where: {'project_id': projectId},
      columns: ['id', 'class_name', 'data_json'],
    );
    final rawFields = await database.query(
      DatabaseTables.certificateFields,
      where: {'project_id': projectId},
      columns: [
        'id',
        'created_at',
        'class_name',
        'source',
        'font_id',
        'position_json',
        'style_json',
      ],
    );
    final fontRows = await database.query(
      DatabaseTables.fonts,
      columns: ['id', 'family'],
    );
    final fontFamiliesById = <String, String>{
      for (final font in fontRows)
        if (font['id'] != null && font['family'] != null)
          font['id'].toString(): font['family'].toString(),
    };
    final fields = sortCertificateFieldsByLayerOrder(
      rawFields.map((field) {
        final style = _decodeJsonMap(field['style_json']);
        final fontId = field['font_id']?.toString();
        final family = fontId == null ? null : fontFamiliesById[fontId];
        if (family != null && family.isNotEmpty) {
          style['font_family'] = family;
        }
        return <String, Object?>{...field, 'style_json': jsonEncode(style)};
      }).toList(),
    );
    final projects = await database.query(
      DatabaseTables.projects,
      where: {'id': projectId},
      columns: ['template_id', 'settings_json'],
    );
    final project = projects.isEmpty
        ? const <String, Object?>{}
        : projects.first;
    final templateId = project['template_id'] as String?;
    final templates = templateId == null
        ? const <Map<String, Object?>>[]
        : await database.query(
            DatabaseTables.templates,
            where: {'id': templateId},
            columns: ['file_path', 'width', 'height', 'dpi', 'format'],
          );
    final template = <String, Object?>{
      if (templates.isNotEmpty) ...templates.first,
    };
    final templatePath = template['file_path'] as String? ?? '';
    final templateBytes = await _cachedTemplateBytes(templatePath);
    if (templateId != null && templateBytes == null) {
      throw StateError(
        'The selected certificate background is unavailable. '
        'Edit the template, choose its image again, and retry generation.',
      );
    }
    if (templateBytes != null) {
      final dimensions = TemplateImageDimensions.fromBytes(templateBytes);
      template['width'] = dimensions.width;
      template['height'] = dimensions.height;
    }
    final projectSettings = _decodeProjectSettings(project['settings_json']);
    final mapping = _decodeMapping(projectSettings['mapping']);
    final issueDate = DateTime.now().toUtc().toIso8601String().split('T').first;
    final jobId =
        'generation-$projectId-${DateTime.now().microsecondsSinceEpoch}';
    if (allRecords.isEmpty) {
      return CertificateGenerationResult(
        jobId: jobId,
        status: 'empty',
        total: 0,
        generated: 0,
        failed: 0,
        errors: const [
          'Import at least one recipient before generating certificates.',
        ],
      );
    }
    final completedRecordIds = regenerateAll
        ? <String>{}
        : await _completedRecordIds(projectId);
    final records = regenerateAll
        ? allRecords
        : allRecords
              .where(
                (record) =>
                    !completedRecordIds.contains(record['id']?.toString()),
              )
              .toList();
    if (records.isEmpty) {
      return CertificateGenerationResult(
        jobId: jobId,
        status: 'up-to-date',
        total: 0,
        generated: 0,
        failed: 0,
        errors: const [],
      );
    }
    onProgress?.call(0, records.length);

    // Prepare the source image once for the whole batch. Existing high-density
    // backgrounds are reused unchanged; lower-density images are enhanced only
    // to the effective 300-DPI resolution required by the designer canvas.
    final templateDpi = _number(template['dpi'], 96).clamp(1, 1200);
    final backgroundCanvasWidth = _number(template['width'], 1000);
    final backgroundCanvasHeight = _number(template['height'], 700);
    final captureBackgroundBytes =
        canvasCapture == null || templateBytes == null
        ? templateBytes
        : await _preparePdfBackgroundInIsolate(
                templateBytes,
                targetPixelRatio: 300 / templateDpi,
                canvasWidth: backgroundCanvasWidth,
                canvasHeight: backgroundCanvasHeight,
              ) ??
              templateBytes;

    final errors = <String>[];
    var generated = 0;
    final keyPair = await _keyPair(projectId);
    for (var index = 0; index < records.length; index++) {
      await _yieldToUi();
      final record = records[index];
      final recordId = record['id']! as String;
      final completed = index + 1;
      try {
        try {
          final data = _decodeData(record['data_json']);
          final values = <String, dynamic>{
            'record_class':
                _mappedValue(data, mapping, 'record_class') ??
                record['class_name'] ??
                '${index + 1}',
            'issue_date': issueDate,
            ...data,
          };
          for (final entry in mapping.entries) {
            final value = _valueForKey(data, entry.key);
            if (value != null && entry.value != 'custom') {
              values[entry.value] = value;
            }
          }
          for (final field in fields) {
            final source = field['source'] as String?;
            final rawClassName = field['class_name'] as String?;
            final className = canonicalFieldClassId(
              rawClassName?.trim().isNotEmpty == true
                  ? rawClassName!
                  : source ?? '',
            );
            if (source != null && source.trim().isNotEmpty) {
              final value = _valueForKey(data, source) ?? '';
              values[className] = value;
              values[source] = value;
            }
          }
          final certificateId = 'certificate-$projectId-$recordId';
          final document = canonicalJsonBytes({
            'project_id': projectId,
            'record_id': recordId,
            'fields': values,
          });
          // Sign the unsigned verification record exactly once. Signing an
          // already signed record makes verification fail after regeneration.
          final signedRecord = await createVerificationRecord(
            {
              'institution_id': institutionId,
              'project_id': projectId,
              'certificate_id': certificateId,
              'record_id': recordId,
              'public_key': keyPair.publicRecord(),
              'fields': values,
            },
            document,
            keyPair.privateKey,
          );
          // The QR payload is rendered into the artifact itself. Including an
          // artifact hash inside that payload would create a circular hash, so
          // the signed document record is intentionally the QR source of truth.
          final List<int> pdfBytes;
          final List<int> pngBytes;
          if (canvasCapture != null) {
            final defaultFontBytes = await _loadArabicFontBytes();
            final fontBytesByFamily = await (_projectFontBytes ??=
                _loadProjectFontBytes(defaultFontBytes));
            final capturedBytes = await canvasCapture!(
              values: values,
              fields: fields,
              record: signedRecord,
              templateBytes: captureBackgroundBytes,
              template: template,
              fontBytesByFamily: fontBytesByFamily,
            );
            final canvasBytes =
                fields.any((field) {
                  final style = _decodeJsonMap(field['style_json']);
                  return style['kind'] == 'qr' && style['visible'] != false;
                })
                ? await _redrawQrOnPngInIsolate(
                    imageBytes: capturedBytes,
                    record: signedRecord,
                    fields: fields,
                    template: template,
                  )
                : capturedBytes;
            // Keep the exact canvas snapshot for both formats, but move PDF
            // compression and PNG metadata copying off Flutter's UI isolate.
            final rendered = await _renderCapturedArtifactsInIsolate(
              canvasBytes: canvasBytes,
              record: signedRecord,
              template: template,
            );
            pdfBytes = rendered['pdf']!;
            pngBytes = rendered['png']!;
          } else {
            // The legacy branch remains available to non-UI callers and native
            // tests. The app generation screen always injects the Flutter
            // canvas capture above, so its PDF and PNG share one rendering.
            pdfBytes = await _renderPdfInIsolate(
              values,
              fields,
              signedRecord,
              templateBytes,
              template,
            );
            pngBytes = CertificateArtifactRenderer.appendEmbeddedRecord(
              await _rasterizePdf(pdfBytes),
              signedRecord,
            );
          }
          final savedArtifacts = await Future.wait([
            artifactStore.save(
              certificateId: certificateId,
              extension: 'pdf',
              bytes: pdfBytes,
            ),
            artifactStore.save(
              certificateId: certificateId,
              extension: 'png',
              bytes: pngBytes,
            ),
          ]);
          final pdfPath = savedArtifacts[0];
          final imagePath = savedArtifacts[1];
          final now = DateTime.now().toUtc().toIso8601String();
          final certificateValues = {
            'id': certificateId,
            'project_id': projectId,
            'record_id': recordId,
            'file_path': pdfPath,
            'image_path': imagePath,
            'document_json': utf8.decode(document),
            'status': 'signed',
            'document_hash': signedRecord['document_hash'],
            'created_at': now,
            'updated_at': now,
          };
          // Keep rendering and artifact I/O outside the SQLCipher transaction;
          // only the related certificate records are committed atomically.
          database.beginBatch();
          await database.upsert(DatabaseTables.certificates, certificateValues);
          final verificationId = 'verification-$certificateId';
          final verificationValues = {
            'id': verificationId,
            'certificate_id': certificateId,
            'institution_id': institutionId,
            'project_id': projectId,
            'payload_json': jsonEncode(signedRecord),
            'signature': signedRecord['signature'],
            'created_at': now,
          };
          await database.upsert(
            DatabaseTables.verificationRecords,
            verificationValues,
          );
          generated++;
        } catch (error) {
          final message = 'Row ${index + 1}: $error';
          errors.add(message);
          // Roll back the row's atomic certificate writes before recording
          // the failure outside the failed transaction.
          await database.endBatch();
        }
      } finally {
        await database.endBatch();
      }
      onProgress?.call(completed, records.length);
      await _yieldToUi();
    }
    final status = generated == records.length
        ? 'completed'
        : generated == 0
        ? 'failed'
        : 'partial';
    return CertificateGenerationResult(
      jobId: jobId,
      status: status,
      total: records.length,
      generated: generated,
      failed: records.length - generated,
      errors: errors,
    );
  }

  Future<List<int>> _renderPdfInIsolate(
    Map<String, dynamic> values,
    List<Map<String, Object?>> fields,
    Map<String, dynamic> record,
    List<int>? templateBytes,
    Map<String, Object?> template,
  ) async {
    final fontBytes = await _loadArabicFontBytes();
    final boldFontBytes = await _loadArabicBoldFontBytes();
    final fontBytesByFamily = await (_projectFontBytes ??=
        _loadProjectFontBytes(fontBytes));
    final worker = _pdfWorker ??= await PdfRenderWorker.start(
      fontBytesByFamily: fontBytesByFamily,
      boldFontBytesByFamily: {'Cairo': boldFontBytes},
      templateBytes: templateBytes,
      template: template,
    );
    return worker.render({
      'values': values,
      'fields': fields,
      'record': record,
      // The worker owns the decoded/enhanced background. Keeping this null
      // prevents every certificate from decoding and transferring it again.
      'templateBytes': null,
      'template': template,
      'preparedBackgroundBytes': null,
    });
  }

  Future<Set<String>> _completedRecordIds(String projectId) async {
    final certificates = await database.query(
      DatabaseTables.certificates,
      where: {'project_id': projectId, 'status': 'signed'},
      columns: ['record_id', 'file_path', 'image_path'],
    );
    final completed = <String>{};
    for (final certificate in certificates) {
      final recordId = certificate['record_id']?.toString();
      final pdfPath = certificate['file_path']?.toString();
      final imagePath = certificate['image_path']?.toString();
      if (recordId == null ||
          recordId.isEmpty ||
          pdfPath == null ||
          pdfPath.isEmpty ||
          imagePath == null ||
          imagePath.isEmpty) {
        continue;
      }
      try {
        final artifacts = await Future.wait([
          artifactStore.read(pdfPath),
          artifactStore.read(imagePath),
        ]);
        if (artifacts.every((bytes) => bytes != null && bytes.isNotEmpty)) {
          completed.add(recordId);
        }
      } on Object {
        // Treat unreadable artifacts as missing so the user can repair them.
      }
    }
    return completed;
  }

  Future<Map<String, List<int>>> _loadProjectFontBytes(
    List<int> defaultFontBytes,
  ) async {
    final result = <String, List<int>>{'Cairo': defaultFontBytes};
    final rows = await database.query(DatabaseTables.fonts);
    for (final row in rows) {
      final family = row['family']?.toString().trim();
      final path = row['file_path']?.toString().trim();
      if (family == null || family.isEmpty || path == null || path.isEmpty) {
        continue;
      }
      final storedBytes = row['font_bytes'];
      final bytes = storedBytes is List
          ? List<int>.from(storedBytes)
          : await readTemplateBytes(path);
      if (bytes != null && bytes.isNotEmpty) result[family] = bytes;
    }
    return result;
  }

  Future<List<int>?> _cachedTemplateBytes(String path) async {
    if (path.isEmpty) return null;
    return (_templateBytesCache[path] ??= readTemplateBytes(
      path,
    )).then((bytes) => bytes == null ? null : List<int>.unmodifiable(bytes));
  }

  Future<List<int>> _rasterizePdf(List<int> pdfBytes) async {
    final raster = await Printing.raster(
      Uint8List.fromList(pdfBytes),
      dpi: 300,
    ).first;
    final pngBytes = await raster.toPng();
    return pngBytes;
  }

  Future<List<int>> _loadArabicFontBytes() async {
    return _arabicFontBytes ??= () async {
      final bytes = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    }();
  }

  Future<List<int>> _loadArabicBoldFontBytes() async {
    return _arabicBoldFontBytes ??= () async {
      final bytes = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    }();
  }

  Future<void> _yieldToUi() => Future<void>.delayed(Duration.zero);

  double _number(Object? value, double fallback) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;

  Future<CertificateKeyPair> _keyPair(String projectId) async {
    final stored = await keyStorage.read('project.$projectId.key');
    final seed = stored == null ? generateMasterKey() : _hexDecode(stored);
    if (stored == null) {
      await keyStorage.write(
        'project.$projectId.key',
        seed.map((value) => value.toRadixString(16).padLeft(2, '0')).join(),
      );
    }
    return CertificateKeyPair.fromSeed(seed);
  }

  List<int> _hexDecode(String value) => [
    for (var i = 0; i < value.length; i += 2)
      int.parse(value.substring(i, i + 2), radix: 16),
  ];
  Map<String, dynamic> _decodeData(Object? raw) {
    if (raw is! String) return {};
    final value = jsonDecode(raw);
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  Map<String, dynamic> _decodeProjectSettings(Object? raw) {
    if (raw is! String || raw.isEmpty) return {};
    final value = jsonDecode(raw);
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  Map<String, dynamic> _decodeJsonMap(Object? raw) {
    if (raw is! String || raw.isEmpty) return {};
    final value = jsonDecode(raw);
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  Map<String, String> _decodeMapping(Object? raw) {
    if (raw is! String) return {};
    final value = jsonDecode(raw);
    if (value is! Map) return {};
    return value.map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    );
  }

  String? _mappedValue(
    Map<String, dynamic> data,
    Map<String, String> mapping,
    String target,
  ) {
    for (final entry in mapping.entries) {
      if (entry.value == target) {
        final value = _valueForKey(data, entry.key);
        if (value != null) return value.toString();
      }
    }
    return null;
  }

  dynamic _valueForKey(Map<String, dynamic> data, String key) {
    final exact = data[key];
    if (exact != null) return exact;
    final normalizedKey = _normalizeKey(key);
    for (final entry in data.entries) {
      if (_normalizeKey(entry.key) == normalizedKey) return entry.value;
    }
    return null;
  }

  String _normalizeKey(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
}

Future<List<int>?> _preparePdfBackgroundInIsolate(
  List<int> templateBytes, {
  required double targetPixelRatio,
  required double canvasWidth,
  required double canvasHeight,
}) => Isolate.run(
  () => CertificateArtifactRenderer.preparePdfBackground(
    templateBytes,
    targetPixelRatio: targetPixelRatio,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
  ),
);

Future<Map<String, List<int>>> _renderCapturedArtifactsInIsolate({
  required List<int> canvasBytes,
  required Map<String, dynamic> record,
  required Map<String, Object?> template,
}) => Isolate.run(() async {
  final pdfBytes = await CertificateArtifactRenderer.renderPdfFromPng(
    imageBytes: canvasBytes,
    record: record,
    template: template,
  );
  final pngBytes = CertificateArtifactRenderer.appendEmbeddedRecord(
    canvasBytes,
    record,
  );
  return {'pdf': pdfBytes, 'png': pngBytes};
});

Future<List<int>> _redrawQrOnPngInIsolate({
  required List<int> imageBytes,
  required Map<String, dynamic> record,
  required List<Map<String, Object?>> fields,
  required Map<String, Object?> template,
}) => Isolate.run(
  () => CertificateArtifactRenderer.redrawQrOnPng(
    imageBytes: imageBytes,
    record: record,
    fields: fields,
    template: template,
  ),
);
