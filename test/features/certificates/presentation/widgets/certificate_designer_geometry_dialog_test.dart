import 'dart:convert';

import 'package:certificate_studio/core/database/app_database.dart';
import 'package:certificate_studio/core/database/database_tables.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cancels a geometry draft and applies a locked aspect ratio', (
    tester,
  ) async {
    final database = await _createDesignerDatabase();
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      await database.close();
    });

    await _pumpDesigner(tester, database);
    await _openProperties(tester);
    await tester.tap(find.byKey(const ValueKey('designer-position-size')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('name-field-geometry-x')),
      '900',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('designer-position-size')));
    await tester.pumpAndSettle();
    final xField = find.byKey(const ValueKey('name-field-geometry-x'));
    expect(tester.widget<TextField>(xField).controller!.text, '200');

    await tester.tap(find.byKey(const ValueKey('designer-aspect-ratio')));
    await tester.enterText(
      find.byKey(const ValueKey('name-field-geometry-width')),
      '800',
    );
    await tester.pump();
    final heightField = find.byKey(
      const ValueKey('name-field-geometry-height'),
    );
    expect(tester.widget<TextField>(heightField).controller!.text, '160');

    tester.testTextInput.hide();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-geometry-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('designer-save')));
    await tester.pumpAndSettle();

    final rows = await database.query(
      DatabaseTables.certificateFields,
      where: {'id': 'name-field'},
    );
    final position = jsonDecode(rows.single['position_json']! as String) as Map;
    expect((position['x'] as num).toDouble(), 200);
    expect((position['width'] as num).toDouble(), 800);
    expect((position['height'] as num).toDouble(), 160);
  });

  testWidgets(
    'opens the compact property controls in a bottom bar on narrow screens',
    (tester) async {
      final database = await _createDesignerDatabase();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 860);
      addTearDown(() async {
        tester.view.reset();
        await database.close();
      });

      await _pumpDesigner(tester, database);
      await tester.tap(find.byTooltip('Elements'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('recipient_name'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar')),
        findsOneWidget,
      );
      final positionButton = find.byKey(
        const ValueKey('designer-position-size'),
      );
      expect(positionButton, findsOneWidget);
      await tester.ensureVisible(positionButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(positionButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('name-field-geometry-width')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<InMemoryAppDatabase> _createDesignerDatabase() async {
  final database = InMemoryAppDatabase();
  await database.open();
  const now = '2026-12-05T00:00:00.000Z';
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
  await database.insert(DatabaseTables.templates, {
    'id': 'template-1',
    'name': 'Demo template',
    'file_path': 'missing-template.png',
    'width': 1600,
    'height': 1100,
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
      'x': 200,
      'y': 200,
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
  return database;
}

Future<void> _pumpDesigner(
  WidgetTester tester,
  InMemoryAppDatabase database,
) async {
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
}

Future<void> _openProperties(WidgetTester tester) async {
  await tester.tap(find.text('Aisha'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('designer-position-size')));
  await tester.pumpAndSettle();
}
