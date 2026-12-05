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

  testWidgets(
    'transparent is available in all palettes and saved to recent colors',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _pumpDesigner(tester);
      debugPrint('color-flow: pumped designer');
      await _openColorPicker(tester);
      debugPrint('color-flow: opened picker');

      final standardTransparent = find.byKey(
        const ValueKey('designer-color-transparent-standard'),
      );
      final paletteTransparent = find.byKey(
        const ValueKey('designer-color-transparent-palette'),
      );
      expect(standardTransparent, findsOneWidget);
      expect(paletteTransparent, findsOneWidget);

      await tester.tap(paletteTransparent);
      await tester.pump();
      debugPrint('color-flow: selected transparent');
      await tester.tap(find.byKey(const ValueKey('designer-color-apply')));
      await tester.pumpAndSettle();
      debugPrint('color-flow: applied transparent');

      expect(
        tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
        '#00000000',
      );
      expect(await RecentDesignerColorStore().read(), [
        RecentDesignerColorStore.transparentColor,
      ]);

      await tester.tapAt(tester.getCenter(_fieldWithText('Aisha')));
      await tester.pumpAndSettle();
      debugPrint('color-flow: reselected field');
      final propertiesButton = find.byTooltip('Field properties');
      if (propertiesButton.evaluate().isNotEmpty) {
        await tester.tap(propertiesButton);
        await tester.pumpAndSettle();
        debugPrint('color-flow: reopened properties');
      }
      final colorInput = find.byKey(const ValueKey('designer-color-input'));
      await tester.ensureVisible(colorInput);
      await tester.pumpAndSettle();
      await tester.tap(colorInput);
      await tester.pumpAndSettle();
      debugPrint('color-flow: reopened picker');

      expect(
        find.byKey(const ValueKey('designer-color-transparent-recent')),
        findsOneWidget,
      );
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

  testWidgets('eyedropper samples the blank background and reopens the panel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    Offset? sampledPosition;
    await _pumpDesigner(
      tester,
      colorSampler: (_, position) async {
        sampledPosition = position;
        return '#FFFFFF';
      },
    );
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
    expect(sampledPosition, isNotNull);
    expect(sampledPosition!.dx, greaterThan(0));
    expect(sampledPosition!.dy, greaterThan(0));
  });

  testWidgets('eyedropper picks the color of a single field', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var samplerCalls = 0;
    await _pumpDesigner(
      tester,
      colorSampler: (_, _) async {
        samplerCalls++;
        return '#FFFFFF';
      },
    );
    await _openColorPicker(tester);
    await _startCanvasPick(tester);

    final hitArea = find.byKey(const ValueKey('canvas-color-pick-hit-area'));
    final viewport = tester.getRect(find.byType(InteractiveViewer));
    final visibleField = tester
        .getRect(_fieldWithText('Aisha'))
        .intersect(tester.getRect(hitArea))
        .intersect(viewport);
    expect(visibleField.isEmpty, isFalse);
    await tester.tapAt(visibleField.center);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('designer-color-hex')))
          .controller!
          .text,
      '#20332B',
    );
    expect(samplerCalls, 0);
  });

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

  testWidgets(
    'narrow-screen eyedropper restores the panel using the tapped canvas point',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      Offset? sampledPosition;
      await _pumpDesigner(
        tester,
        surfaceSize: const Size(480, 900),
        colorSampler: (_, position) async {
          sampledPosition = position;
          return '#89ABCD';
        },
      );
      await _openColorPicker(tester);
      await _startCanvasPick(tester);

      final hitArea = find.byKey(const ValueKey('canvas-color-pick-hit-area'));
      final hitRect = tester.getRect(hitArea);
      final viewport = tester.getRect(find.byType(InteractiveViewer));
      final visibleCanvasArea = hitRect.intersect(viewport);
      final tapPoint = visibleCanvasArea.bottomRight - const Offset(16, 16);
      expect(visibleCanvasArea.isEmpty, isFalse);
      expect(
        tester.getRect(_fieldWithText('Aisha')).contains(tapPoint),
        isFalse,
      );
      await tester.tapAt(tapPoint);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('designer-color-picker')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('designer-color-hex')))
            .controller!
            .text,
        '#89ABCD',
      );
      expect(
        tester.widget<CertificateCanvasField>(_fieldWithText('Aisha')).color,
        '#20332B',
      );
      expect(sampledPosition, isNotNull);
      final expectedPosition = Offset(
        (tapPoint.dx - hitRect.left) * 1600 / hitRect.width,
        (tapPoint.dy - hitRect.top) * 1100 / hitRect.height,
      );
      expect(sampledPosition!.dx, closeTo(expectedPosition.dx, 1));
      expect(sampledPosition!.dy, closeTo(expectedPosition.dy, 1));
    },
  );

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
  await tester.tap(colorInput);
  await tester.pumpAndSettle();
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
