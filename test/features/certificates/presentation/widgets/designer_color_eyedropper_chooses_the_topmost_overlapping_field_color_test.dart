// ignore_for_file: unnecessary_import, unused_element

import 'dart:convert';

import 'package:certificate_studio/core/database/app_database.dart';
import 'package:certificate_studio/core/database/database_tables.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:certificate_studio/features/certificates/presentation/utils/recent_designer_color_store.dart';
import 'package:certificate_studio/features/certificates/presentation/widgets/certificate_canvas_visual.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('eyedropper chooses the topmost overlapping field color', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var samplerCalls = 0;
    await _pumpDesigner(
      tester,
      additionalFields: [
        _staticFieldRow(
          id: 'top-field',
          text: 'Top layer',
          color: '#C02040',
          x: 320,
          y: 220,
          width: 100,
          height: 150,
          now: DateTime.utc(2026, 11, 10).toIso8601String(),
        ),
      ],
      colorSampler: (_, _) async {
        samplerCalls++;
        return '#FFFFFF';
      },
    );
    await _openColorPicker(tester);
    await _startCanvasPick(tester);

    final hitArea = find.byKey(const ValueKey('canvas-color-pick-hit-area'));
    final viewport = tester.getRect(find.byType(InteractiveViewer));
    final overlap = tester
        .getRect(_fieldWithText('Aisha'))
        .intersect(tester.getRect(_fieldWithText('Top layer')))
        .intersect(tester.getRect(hitArea))
        .intersect(viewport);
    expect(overlap.isEmpty, isFalse);
    await tester.tapAt(overlap.center);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('designer-color-hex')))
          .controller!
          .text,
      '#C02040',
    );
    expect(samplerCalls, 0);
  });
}

Future<void> _openColorPicker(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(_fieldWithText('Aisha')));
  await tester.pumpAndSettle();
  final propertiesButton = find.byTooltip('Field properties');
  if (propertiesButton.evaluate().isNotEmpty) {
    await tester.tap(propertiesButton);
    await tester.pumpAndSettle();
  }
  final colorInput = find.byKey(const ValueKey('designer-color-input'));
  await tester.ensureVisible(colorInput);
  await tester.pumpAndSettle();
  await tester.tap(colorInput);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  expect(find.byKey(const ValueKey('designer-color-picker')), findsOneWidget);
}

Future<void> _startCanvasPick(WidgetTester tester) async {
  final eyedropper = find.byKey(const ValueKey('designer-color-eyedropper'));
  await tester.ensureVisible(eyedropper);
  await tester.pumpAndSettle();
  await tester.tap(eyedropper);
  await tester.pumpAndSettle();
  expect(
    find.byKey(const ValueKey('canvas-color-pick-hit-area')),
    findsOneWidget,
  );
}

Finder _fieldWithText(String text) => find.byWidgetPredicate(
  (widget) => widget is CertificateCanvasField && widget.text == text,
);

Map<String, Object?> _staticFieldRow({
  required String id,
  required String text,
  required String color,
  required double x,
  required double y,
  required double width,
  required double height,
  required String now,
}) => {
  'id': id,
  'project_id': 'project-1',
  'class_name': 'static_text',
  'source': '',
  'position_json': jsonEncode({
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  }),
  'style_json': jsonEncode({
    'kind': 'static',
    'text': text,
    'font_size': 28,
    'font_family': 'Cairo',
    'color': color,
    'alignment': 'left',
    'direction': 'ltr',
  }),
  'created_at': now,
  'updated_at': now,
};

Future<void> _pumpDesigner(
  WidgetTester tester, {
  DesignerCanvasColorSampler? colorSampler,
  Size surfaceSize = const Size(800, 900),
  List<Map<String, Object?>> additionalFields = const [],
}) async {
  final database = InMemoryAppDatabase();
  await database.open();
  await RecentDesignerColorStore().read();
  final now = DateTime.utc(2026, 11, 10).toIso8601String();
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
  for (final field in additionalFields) {
    await database.insert(DatabaseTables.certificateFields, field);
  }
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(null);
    await database.close();
  });
  await tester.pumpWidget(
    MaterialApp(
      home: CertificateDesignerScreen(
        database: database,
        projectId: 'project-1',
        projectName: 'Demo project',
        colorSampler: colorSampler,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
