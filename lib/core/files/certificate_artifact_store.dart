import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'certificate_artifact_file_backend_stub.dart'
    if (dart.library.io) 'certificate_artifact_file_backend_io.dart'
    as platform;

abstract interface class CertificateArtifactStore {
  Future<String> save({
    required String certificateId,
    required String extension,
    required List<int> bytes,
  });
  Future<Uint8List?> read(String reference);
  Future<void> delete(String reference);
}

abstract interface class CertificateArtifactFileBackend {
  Future<bool> write(String reference, List<int> bytes);
  Future<Uint8List?> read(String reference);
  Future<void> delete(String reference);
}

class PlatformCertificateArtifactFileBackend
    implements CertificateArtifactFileBackend {
  const PlatformCertificateArtifactFileBackend();

  @override
  Future<bool> write(String reference, List<int> bytes) =>
      platform.writeCertificateArtifactFile(reference, bytes);

  @override
  Future<Uint8List?> read(String reference) =>
      platform.readCertificateArtifactFile(reference);

  @override
  Future<void> delete(String reference) =>
      platform.deleteCertificateArtifactFile(reference);
}

/// Keeps the existing artifact:// references while storing binary files on
/// disk on native platforms. Older SharedPreferences artifacts are migrated
/// lazily when read, so existing workspaces remain usable.
class SharedPreferencesCertificateArtifactStore
    implements CertificateArtifactStore {
  SharedPreferencesCertificateArtifactStore({
    this._preferences,
    CertificateArtifactFileBackend? fileBackend,
  }) : _fileBackend =
           fileBackend ?? const PlatformCertificateArtifactFileBackend();

  SharedPreferences? _preferences;
  final CertificateArtifactFileBackend _fileBackend;

  @override
  Future<String> save({
    required String certificateId,
    required String extension,
    required List<int> bytes,
  }) async {
    final reference = 'artifact://certificates/$certificateId.$extension';
    if (await _fileBackend.write(reference, bytes)) return reference;

    final saved = await (await _getPreferences()).setString(
      _key(reference),
      base64Encode(bytes),
    );
    if (!saved) {
      throw StateError('The certificate artifact could not be persisted.');
    }
    return reference;
  }

  @override
  Future<Uint8List?> read(String reference) async {
    final fileBytes = await _fileBackend.read(reference);
    if (fileBytes != null) return fileBytes;

    final preferences = await _getPreferences();
    final encoded = preferences.getString(_key(reference));
    if (encoded == null) return null;
    final bytes = Uint8List.fromList(base64Decode(encoded));
    try {
      if (await _fileBackend.write(reference, bytes)) {
        await preferences.remove(_key(reference));
      }
    } on Object {
      // Keep the legacy value if migration fails; the returned bytes remain
      // available for this read and a later migration attempt.
    }
    return bytes;
  }

  @override
  Future<void> delete(String reference) async {
    await _fileBackend.delete(reference);
    await (await _getPreferences()).remove(_key(reference));
  }

  Future<SharedPreferences> _getPreferences() async =>
      _preferences ??= await SharedPreferences.getInstance();

  String _key(String reference) => 'certificate_artifact:$reference';
}

class InMemoryCertificateArtifactStore implements CertificateArtifactStore {
  final Map<String, Uint8List> artifacts = {};

  @override
  Future<String> save({
    required String certificateId,
    required String extension,
    required List<int> bytes,
  }) async {
    final reference = 'artifact://certificates/$certificateId.$extension';
    artifacts[reference] = Uint8List.fromList(bytes);
    return reference;
  }

  @override
  Future<Uint8List?> read(String reference) async => artifacts[reference];

  @override
  Future<void> delete(String reference) async => artifacts.remove(reference);
}
