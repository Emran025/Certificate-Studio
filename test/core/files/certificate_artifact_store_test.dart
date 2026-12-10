import 'dart:convert';
import 'dart:typed_data';

import 'package:certificate_studio/core/files/certificate_artifact_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryArtifactFileBackend implements CertificateArtifactFileBackend {
  final Map<String, Uint8List> artifacts = {};
  bool supported = true;

  @override
  Future<void> delete(String reference) async {
    artifacts.remove(reference);
  }

  @override
  Future<Uint8List?> read(String reference) async => artifacts[reference];

  @override
  Future<bool> write(String reference, List<int> bytes) async {
    if (!supported) return false;
    artifacts[reference] = Uint8List.fromList(bytes);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'saves native artifacts through the file backend without Base64 prefs',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final fileBackend = MemoryArtifactFileBackend();
      final store = SharedPreferencesCertificateArtifactStore(
        fileBackend: fileBackend,
      );
      final bytes = List<int>.generate(256, (index) => index);

      final reference = await store.save(
        certificateId: 'cert-1',
        extension: 'png',
        bytes: bytes,
      );

      expect(fileBackend.artifacts[reference], bytes);
      expect(preferences.getString('certificate_artifact:$reference'), isNull);
      expect(await store.read(reference), bytes);
    },
  );

  test(
    'migrates and preserves artifacts previously stored in SharedPreferences',
    () async {
      const reference = 'artifact://certificates/cert-old.pdf';
      const key = 'certificate_artifact:$reference';
      final bytes = [37, 80, 68, 70, 1, 2, 3];
      SharedPreferences.setMockInitialValues({key: base64Encode(bytes)});
      final preferences = await SharedPreferences.getInstance();
      final fileBackend = MemoryArtifactFileBackend();
      final store = SharedPreferencesCertificateArtifactStore(
        fileBackend: fileBackend,
      );

      expect(await store.read(reference), bytes);
      expect(fileBackend.artifacts[reference], bytes);
      expect(preferences.getString(key), isNull);
    },
  );

  test(
    'continues using SharedPreferences when file storage is unsupported',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final fileBackend = MemoryArtifactFileBackend()..supported = false;
      final store = SharedPreferencesCertificateArtifactStore(
        fileBackend: fileBackend,
      );
      final bytes = [137, 80, 78, 71];

      final reference = await store.save(
        certificateId: 'cert-web',
        extension: 'png',
        bytes: bytes,
      );

      expect(
        preferences.getString('certificate_artifact:$reference'),
        base64Encode(bytes),
      );
      expect(await store.read(reference), bytes);
    },
  );
}
