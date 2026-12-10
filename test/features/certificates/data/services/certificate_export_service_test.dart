import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:certificate_studio/core/files/certificate_artifact_store.dart';
import 'package:certificate_studio/features/certificates/data/services/certificate_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeArtifactStore implements CertificateArtifactStore {
  FakeArtifactStore(this.values);
  final Map<String, List<int>> values;

  @override
  Future<void> delete(String path) async {
    values.remove(path);
  }

  @override
  Future<Uint8List?> read(String path) async {
    final bytes = values[path];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<String> save({
    required String certificateId,
    required String extension,
    required List<int> bytes,
  }) async {
    final path = 'fake://$certificateId.$extension';
    values[path] = bytes;
    return path;
  }
}

void main() {
  test(
    'exportSingle returns null when certificate has no artifact reference',
    () async {
      final service = CertificateExportService(
        artifactStore: FakeArtifactStore({}),
      );

      final result = await service.exportSingle(
        certificate: const {'id': 'cert-1'},
        extension: 'pdf',
        fileName: 'certificate',
      );

      expect(result, isNull);
    },
  );

  test('exportZip returns null for an empty certificate set', () async {
    final service = CertificateExportService(
      artifactStore: FakeArtifactStore({}),
    );

    final result = await service.exportZip(
      certificates: const [],
      fileName: 'certificates',
      extensions: {'pdf'},
    );

    expect(result, isNull);
  });

  test(
    'exportZip suffixes duplicate names and preserves each certificate image and PDF bytes',
    () async {
      final artifacts = FakeArtifactStore({
        'pdf://a': [37, 80, 68, 70, 1],
        'png://a': [137, 80, 78, 71, 1],
        'pdf://b': [37, 80, 68, 70, 2],
        'png://b': [137, 80, 78, 71, 2],
        'pdf://c': [37, 80, 68, 70, 3],
        'png://c': [137, 80, 78, 71, 3],
      });
      List<int>? savedBytes;
      final service = CertificateExportService(
        artifactStore: artifacts,
        bytesWriter:
            ({
              required String dialogTitle,
              required String fileName,
              required String extension,
              required List<int> bytes,
            }) async {
              savedBytes = List<int>.from(bytes);
              return 'captured.zip';
            },
      );

      final result = await service.exportZip(
        certificates: const [
          {'id': 'cert-a', 'file_path': 'pdf://a', 'image_path': 'png://a'},
          {'id': 'cert-b', 'file_path': 'pdf://b', 'image_path': 'png://b'},
          {'id': 'cert-c', 'file_path': 'pdf://c', 'image_path': 'png://c'},
        ],
        fileName: 'class',
        extensions: {'pdf', 'png'},
        fileNameFor: (_) => 'Student',
      );

      expect(result, 'captured.zip');
      expect(savedBytes, isNotNull);
      final archive = ZipDecoder().decodeBytes(savedBytes!);
      final files = {for (final file in archive.files) file.name: file.content};
      expect(files.keys.toSet(), {
        'Student.pdf',
        'Student.png',
        'Student_1.pdf',
        'Student_1.png',
        'Student_2.pdf',
        'Student_2.png',
      });
      expect(files['Student.png'], [137, 80, 78, 71, 1]);
      expect(files['Student_1.png'], [137, 80, 78, 71, 2]);
      expect(files['Student_2.png'], [137, 80, 78, 71, 3]);
      expect(files['Student.pdf'], [37, 80, 68, 70, 1]);
      expect(files['Student_1.pdf'], [37, 80, 68, 70, 2]);
      expect(files['Student_2.pdf'], [37, 80, 68, 70, 3]);
    },
  );

  test(
    'exports all 131 images without truncation and preserves source bytes',
    () async {
      final values = <String, List<int>>{};
      final certificates = <Map<String, Object?>>[];
      for (var index = 0; index < 131; index++) {
        final pdfReference = 'pdf://$index';
        final imageReference = 'png://$index';
        values[pdfReference] = [37, 80, 68, 70, index];
        values[imageReference] = [137, 80, 78, 71, index];
        certificates.add({
          'id': 'cert-$index',
          'file_path': pdfReference,
          'image_path': imageReference,
        });
      }
      List<int>? savedBytes;
      final service = CertificateExportService(
        artifactStore: FakeArtifactStore(values),
        bytesWriter:
            ({
              required String dialogTitle,
              required String fileName,
              required String extension,
              required List<int> bytes,
            }) async {
              savedBytes = List<int>.from(bytes);
              return 'captured.zip';
            },
      );

      final result = await service.exportZip(
        certificates: certificates,
        fileName: 'all-certificates',
        extensions: {'png'},
        fileNameFor: (row) => row['id']!.toString(),
      );

      expect(result, 'captured.zip');
      final archive = ZipDecoder().decodeBytes(savedBytes!);
      expect(archive.files, hasLength(131));
      final files = {for (final file in archive.files) file.name: file.content};
      for (var index = 0; index < 131; index++) {
        expect(files['cert-$index.png'], [137, 80, 78, 71, index]);
      }
    },
  );

  test(
    'exportZip refuses to create a partial archive when an artifact is missing',
    () async {
      List<int>? savedBytes;
      final service = CertificateExportService(
        artifactStore: FakeArtifactStore({
          'png://a': [137, 80, 78, 71],
        }),
        bytesWriter:
            ({
              required String dialogTitle,
              required String fileName,
              required String extension,
              required List<int> bytes,
            }) async {
              savedBytes = List<int>.from(bytes);
              return 'captured.zip';
            },
      );

      await expectLater(
        service.exportZip(
          certificates: const [
            {
              'id': 'cert-a',
              'file_path': 'missing://a',
              'image_path': 'png://a',
            },
          ],
          fileName: 'class',
          extensions: {'pdf', 'png'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(contains('No partial ZIP was created'), contains('cert-a')),
          ),
        ),
      );
      expect(savedBytes, isNull);
    },
  );
}
