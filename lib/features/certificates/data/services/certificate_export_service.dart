import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../../../core/files/certificate_artifact_store.dart';
import '../../../../core/files/export_file_writer.dart';

enum CertificateExportBundleStyle { flat, perCertificate }

typedef CertificateExportBytesWriter =
    Future<String?> Function({
      required String dialogTitle,
      required String fileName,
      required String extension,
      required List<int> bytes,
    });

abstract interface class CertificateExportServiceContract {
  Future<String?> exportSingle({
    required Map<String, Object?> certificate,
    required String extension,
    required String fileName,
  });
  Future<String?> exportZip({
    required List<Map<String, Object?>> certificates,
    required String fileName,
    required Set<String> extensions,
    String Function(Map<String, Object?> certificate)? fileNameFor,
    CertificateExportBundleStyle style,
  });
}

class CertificateExportService implements CertificateExportServiceContract {
  CertificateExportService({
    CertificateArtifactStore? artifactStore,
    this.database,
    CertificateExportBytesWriter? bytesWriter,
  }) : artifactStore =
           artifactStore ?? SharedPreferencesCertificateArtifactStore(),
       _bytesWriter = bytesWriter ?? saveExportBytes;

  final CertificateArtifactStore artifactStore;
  final AppDatabase? database;
  final CertificateExportBytesWriter _bytesWriter;

  @override
  Future<String?> exportSingle({
    required Map<String, Object?> certificate,
    required String extension,
    required String fileName,
  }) async {
    final reference = extension == 'pdf'
        ? certificate['file_path'] as String?
        : certificate['image_path'] as String?;
    if (reference == null || reference.isEmpty) return null;
    final bytes = await artifactStore.read(reference);
    if (bytes == null || bytes.isEmpty) return null;
    return _bytesWriter(
      dialogTitle: 'Export certificate',
      fileName: '$fileName.$extension',
      bytes: bytes,
      extension: extension,
    );
  }

  @override
  Future<String?> exportZip({
    required List<Map<String, Object?>> certificates,
    required String fileName,
    required Set<String> extensions,
    String Function(Map<String, Object?> certificate)? fileNameFor,
    CertificateExportBundleStyle style = CertificateExportBundleStyle.flat,
  }) async {
    if (certificates.isEmpty || extensions.isEmpty) return null;

    final usedNames = <String>{};
    final missingArtifacts = <String>[];
    final archiveEntries = <Map<String, Object?>>[];
    for (final certificate in certificates) {
      final requestedName = fileNameFor?.call(certificate).trim();
      final baseName = requestedName == null || requestedName.isEmpty
          ? certificate['id']?.toString() ?? 'certificate'
          : requestedName;
      final name = _nextUniqueName(baseName, usedNames);
      final files = <Map<String, Object?>>[];
      for (final extension in extensions) {
        final reference = extension == 'pdf'
            ? certificate['file_path'] as String?
            : certificate['image_path'] as String?;
        final artifactId = certificate['id']?.toString() ?? name;
        if (reference == null || reference.isEmpty) {
          missingArtifacts.add('$artifactId ($extension: no stored reference)');
          continue;
        }
        final bytes = await artifactStore.read(reference);
        if (bytes == null || bytes.isEmpty) {
          missingArtifacts.add(
            '$artifactId ($extension: artifact unavailable)',
          );
          continue;
        }
        files.add({'extension': extension, 'bytes': bytes});
      }
      archiveEntries.add({
        'name': name,
        'files': files,
        if (style == CertificateExportBundleStyle.perCertificate)
          'signature': await _signatureFor(certificate),
      });
    }

    if (missingArtifacts.isNotEmpty) {
      final examples = missingArtifacts.take(5).join(', ');
      throw StateError(
        'Export cancelled: ${missingArtifacts.length} requested file(s) are '
        'unavailable. No partial ZIP was created. Missing: $examples',
      );
    }

    final encoded = await Isolate.run<Uint8List?>(
      () => _encodeArchive(
        archiveEntries,
        style == CertificateExportBundleStyle.perCertificate,
      ),
    );
    if (encoded == null || encoded.isEmpty) return null;
    return _bytesWriter(
      dialogTitle: 'Export certificates',
      fileName: '$fileName.zip',
      bytes: encoded,
      extension: 'zip',
    );
  }

  Future<String> _signatureFor(Map<String, Object?> certificate) async {
    final database = this.database;
    if (database == null) return '';
    final rows = await database.query(
      DatabaseTables.verificationRecords,
      where: {'certificate_id': certificate['id']},
      columns: ['signature', 'payload_json'],
    );
    if (rows.isEmpty) return '';
    final signature = rows.first['signature'];
    if (signature is String && signature.isNotEmpty) return signature;
    return '';
  }
}

String _nextUniqueName(String baseName, Set<String> usedNames) {
  if (usedNames.add(baseName)) return baseName;
  var suffix = 1;
  while (!usedNames.add('${baseName}_$suffix')) {
    suffix++;
  }
  return '${baseName}_$suffix';
}

Uint8List? _encodeArchive(
  List<Map<String, Object?>> certificateEntries,
  bool perCertificate,
) {
  final archive = Archive();
  for (final entry in certificateEntries) {
    final name = entry['name']! as String;
    final files = entry['files']! as List<Map<String, Object?>>;
    if (perCertificate) {
      final nested = Archive();
      for (final file in files) {
        final extension = file['extension']! as String;
        final bytes = file['bytes']! as List<int>;
        nested.addFile(ArchiveFile('$name.$extension', bytes.length, bytes));
      }
      final signature = entry['signature'] as String? ?? '';
      nested.addFile(
        ArchiveFile('signature.txt', signature.length, signature.codeUnits),
      );
      final encoded = ZipEncoder().encode(nested);
      if (encoded != null && encoded.isNotEmpty) {
        archive.addFile(ArchiveFile('$name.zip', encoded.length, encoded));
      }
      continue;
    }
    for (final file in files) {
      final extension = file['extension']! as String;
      final bytes = file['bytes']! as List<int>;
      archive.addFile(ArchiveFile('$name.$extension', bytes.length, bytes));
    }
  }

  final encoded = ZipEncoder().encode(archive);
  if (encoded == null || encoded.isEmpty) return null;
  return Uint8List.fromList(encoded);
}
