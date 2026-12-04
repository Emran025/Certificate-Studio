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
  testWidgets(
    'canceling color changes preserves the field and recent history',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        RecentDesignerColorStore.preferenceKey: ['#123456', '#654321'],
      });
      await _pumpDesigner(tester);
      await _openColorPicker(tester);

      await tester.enterText(
        find.byKey(const ValueKey('designer-color-hex')),
        '#A1B2C3',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('designer-color-cancel')));
      await tester.pumpAndSettle();

      expect(_fieldWithText('Aisha'), findsOneWidget);
      expect(
        tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
        '#20332B',
      );
      expect(await RecentDesignerColorStore().read(), ['#123456', '#654321']);
    },
  );

  testWidgets('clearing history is canceled with the color draft', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      RecentDesignerColorStore.preferenceKey: ['#123456', '#654321'],
    });
    await _pumpDesigner(tester);
    await _openColorPicker(tester);

    await tester.tap(find.byTooltip('Clear recent colors'));
    await tester.pump();
    expect(
      find.textContaining('Recent colors will be cleared when you apply.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('designer-color-cancel')));
    await tester.pumpAndSettle();

    expect(await RecentDesignerColorStore().read(), ['#123456', '#654321']);
  });

  testWidgets('applying a cleared history starts it with the applied color', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      RecentDesignerColorStore.preferenceKey: ['#123456', '#654321'],
    });
    await _pumpDesigner(tester);
    await _openColorPicker(tester);

    await tester.tap(find.byTooltip('Clear recent colors'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-color-apply')));
    await tester.pumpAndSettle();

    expect(await RecentDesignerColorStore().read(), ['#20332B']);
  });

  testWidgets('color picker actions stay above the virtual keyboard', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpDesigner(tester);
    await _openColorPicker(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: 420);
    await tester.pumpAndSettle();

    final keyboardTop = 900.0 - 420;
    expect(
      tester
          .getRect(find.byKey(const ValueKey('designer-color-picker')))
          .bottom,
      lessThanOrEqualTo(keyboardTop),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('designer-color-apply'))).bottom,
      lessThanOrEqualTo(keyboardTop),
    );
  });

  testWidgets('one Apply creates one undoable color edit', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpDesigner(tester);
    await _openColorPicker(tester);

    await tester.enterText(
      find.byKey(const ValueKey('designer-color-hex')),
      '#A1B2C3',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-color-apply')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
      '#A1B2C3',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(
      tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
      '#20332B',
    );
    expect(await RecentDesignerColorStore().read(), ['#A1B2C3']);
  });

  testWidgets('eyedropper samples the canvas and reopens the color panel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpDesigner(tester, colorSampler: (_, _) async => '#FFFFFF');
    await _openColorPicker(tester);

    final eyedropper = find.byKey(const ValueKey('designer-color-eyedropper'));
    await tester.ensureVisible(eyedropper);
    await tester.pumpAndSettle();
    await tester.tap(eyedropper);
    await tester.pumpAndSettle();

    final hitArea = find.byKey(const ValueKey('canvas-color-pick-hit-area'));
    expect(hitArea, findsOneWidget);
    final viewport = tester.getRect(find.byType(InteractiveViewer));
    final visibleCanvasArea = tester.getRect(hitArea).intersect(viewport);
    final tapPoint = visibleCanvasArea.bottomRight - const Offset(16, 16);
    expect(visibleCanvasArea.isEmpty, isFalse);
    expect(visibleCanvasArea.contains(tapPoint), isTrue);
    expect(tester.getRect(_fieldWithText('Aisha')).contains(tapPoint), isFalse);
    await tester.tapAt(tapPoint);
    await tester.pumpAndSettle();

    expect(hitArea, findsNothing);
    expect(find.byKey(const ValueKey('designer-color-picker')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('designer-color-hex')))
          .controller!
          .text,
      '#FFFFFF',
    );
  });

  testWidgets('canceling the eyedropper restores the draft without applying', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpDesigner(tester);
    await _openColorPicker(tester);

    await tester.enterText(
      find.byKey(const ValueKey('designer-color-hex')),
      '#A1B2C3',
    );
    await tester.pump();
    final eyedropper = find.byKey(const ValueKey('designer-color-eyedropper'));
    await tester.ensureVisible(eyedropper);
    await tester.pumpAndSettle();
    await tester.tap(eyedropper);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('canvas-color-pick-hit-area')),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('designer-color-picker')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('designer-color-hex')))
          .controller!
          .text,
      '#A1B2C3',
    );
    expect(
      tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
      '#20332B',
    );
    expect(await RecentDesignerColorStore().read(), isEmpty);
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
  await tester.tap(
    find.descendant(of: colorInput, matching: find.text('#20332B')),
  );
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('designer-color-picker')), findsOneWidget);
}

Finder _fieldWithText(String text) => find.byWidgetPredicate(
  (widget) => widget is CertificateCanvasField && widget.text == text,
);

Future<void> _pumpDesigner(
  WidgetTester tester, {
  DesignerCanvasColorSampler? colorSampler,
}) async {
  final database = InMemoryAppDatabase();
  await database.open();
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
  await tester.binding.setSurfaceSize(const Size(800, 900));
  addTearDown(() async {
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
