import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:certificate_studio/core/database/app_database.dart';
import 'package:certificate_studio/core/database/database_tables.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:certificate_studio/features/certificates/presentation/widgets/certificate_canvas_visual.dart';
import 'package:certificate_studio/features/fonts/presentation/screens/fonts_library_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('imports, saves, selects, and uses a custom font', (
    tester,
  ) async {
    final database = InMemoryAppDatabase();
    await database.open();
    final now = DateTime.utc(2026, 12, 10).toIso8601String();
    await database.insert(DatabaseTables.projects, {
      'id': 'project-1',
      'institution_id': 'institution-1',
      'name': 'Demo project',
      'template_id': 'template-1',
      'settings_json': '{}',
      'project_key_reference': 'key-1',
      'created_at': now,
      'updated_at': now,
    });

    final originalPicker = FilePickerPlatform.instance;
    final fontBytes = File('assets/fonts/Cairo-Regular.ttf').readAsBytesSync();
    FilePickerPlatform.instance = _TestFilePickerPlatform(
      _MemoryPlatformFile(name: 'Imported Typeface.ttf', bytes: fontBytes),
    );
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() async {
      FilePickerPlatform.instance = originalPicker;
      await tester.binding.setSurfaceSize(null);
      await database.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: FontsLibraryScreen(database: database, projectId: 'project-1'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import font').first);
    await tester.pumpAndSettle();

    final fontRows = await database.query(DatabaseTables.fonts);
    expect(fontRows, hasLength(1));
    expect(fontRows.single['name'], 'Imported Typeface');
    expect(List<int>.from(fontRows.single['font_bytes']! as List), fontBytes);
    expect(find.text('Imported Typeface'), findsWidgets);

    await tester.tap(find.text('Use').first);
    await tester.pumpAndSettle();
    final projectRows = await database.query(
      DatabaseTables.projects,
      where: {'id': 'project-1'},
    );
    final settings =
        jsonDecode(projectRows.single['settings_json']! as String)
            as Map<String, dynamic>;
    expect(settings['font_id'], fontRows.single['id']);

    await database.insert(DatabaseTables.templates, {
      'id': 'template-1',
      'name': 'Demo template',
      'file_path': 'missing-template.png',
      'width': 1000,
      'height': 700,
      'dpi': 96,
      'format': 'png',
      'created_at': now,
      'updated_at': now,
    });
    await database.insert(DatabaseTables.records, {
      'id': 'record-1',
      'project_id': 'project-1',
      'class_name': 'student',
      'data_json': jsonEncode({'recipient_name': 'Aisha'}),
      'row_number': 1,
      'created_at': now,
      'updated_at': now,
    });
    await database.insert(DatabaseTables.certificateFields, {
      'id': 'name-field',
      'project_id': 'project-1',
      'class_name': 'recipient_name',
      'source': 'recipient_name',
      'position_json': jsonEncode({
        'x': 100,
        'y': 100,
        'width': 500,
        'height': 100,
      }),
      'style_json': jsonEncode({
        'kind': 'text',
        'font_size': 28,
        'font_family': 'Cairo',
        'color': '#20332B',
        'alignment': 'left',
        'direction': 'ltr',
      }),
      'created_at': now,
      'updated_at': now,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: CertificateDesignerScreen(
          database: database,
          projectId: 'project-1',
          projectName: 'Demo project',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aisha'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('name-field-font-family-Cairo')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Imported Typeface'), findsWidgets);
    await tester.tap(find.text('Imported Typeface').last);
    await tester.pumpAndSettle();

    final canvasField = find.byWidgetPredicate(
      (widget) => widget is CertificateCanvasField && widget.text == 'Aisha',
    );
    expect(
      tester.widget<CertificateCanvasField>(canvasField).fontFamily,
      'Imported Typeface',
    );
  });
}

final class _MemoryPlatformFile extends PlatformFile {
  _MemoryPlatformFile({required this.name, required List<int> bytes})
    : bytes = Uint8List.fromList(bytes);

  @override
  final String name;
  final Uint8List bytes;

  @override
  Uri get uri => Uri.file('/tmp/$name');

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int?> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

final class _TestFilePickerPlatform extends FilePickerPlatform {
  _TestFilePickerPlatform(this.file);

  final PlatformFile file;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => [file];
}
