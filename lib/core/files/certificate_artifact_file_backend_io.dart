import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<bool> writeCertificateArtifactFile(
  String reference,
  List<int> bytes,
) async {
  final file = await _artifactFile(reference);
  await file.writeAsBytes(bytes, flush: true);
  final length = await file.length();
  if (length != bytes.length) {
    throw FileSystemException(
      'The certificate artifact was not fully written.',
      file.path,
    );
  }
  return true;
}

Future<Uint8List?> readCertificateArtifactFile(String reference) async {
  final file = await _artifactFile(reference);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<void> deleteCertificateArtifactFile(String reference) async {
  final file = await _artifactFile(reference);
  if (await file.exists()) await file.delete();
}

Future<File> _artifactFile(String reference) async {
  final supportDirectory = await getApplicationSupportDirectory();
  final directory = Directory(
    '${supportDirectory.path}${Platform.pathSeparator}certificate_artifacts',
  );
  await directory.create(recursive: true);
  final encodedReference = base64Url
      .encode(utf8.encode(reference))
      .replaceAll('=', '');
  return File(
    '${directory.path}${Platform.pathSeparator}$encodedReference.artifact',
  );
}
