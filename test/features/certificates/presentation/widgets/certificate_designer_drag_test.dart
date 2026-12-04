import 'dart:convert';

import 'package:certificate_studio/core/database/app_database.dart';
import 'package:certificate_studio/core/database/database_tables.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:certificate_studio/features/certificates/presentation/widgets/certificate_canvas_visual.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'dragging away from snap points follows the pointer at reduced zoom',
    (tester) async {
      await _pumpDesigner(tester);

      final field = _fieldWithText('Aisha');
      expect(field, findsOneWidget);
      final before = tester.getCenter(field);
      const pointerDelta = Offset(40, 20);

      final gesture = await tester.startGesture(
        before,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(pointerDelta);
      await tester.pump();
      expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      final after = tester.getCenter(field);
      expect(after.dx - before.dx, closeTo(pointerDelta.dx, 1));
      expect(after.dy - before.dy, closeTo(pointerDelta.dy, 1));
      expect(find.byKey(const ValueKey('alignment-guides')), findsNothing);
    },
  );

  testWidgets(
    'snaps object anchors and draws a moving crosshair at its center',
    (tester) async {
      await _pumpDesigner(tester, includeTarget: true);

      final field = _fieldWithText('Aisha');
      final target = _fieldWithText('Target');
      expect(field, findsOneWidget);
      expect(target, findsOneWidget);
      final before = tester.getCenter(field);
      final targetCenter = tester.getCenter(target);

      final gesture = await tester.startGesture(
        before,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(targetCenter - before + const Offset(3, 3));
      await tester.pump();

      final snappedCenter = tester.getCenter(field);
      expect(snappedCenter.dx, closeTo(targetCenter.dx, 1));
      expect(snappedCenter.dy, closeTo(targetCenter.dy, 1));
      expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);

      await gesture.moveBy(const Offset(0, 15));
      await tester.pump();
      final movedCenter = tester.getCenter(field);
      expect(movedCenter.dx, closeTo(targetCenter.dx, 1));
      expect(movedCenter.dy, closeTo(targetCenter.dy + 15, 1));
      expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('alignment-guides')), findsNothing);
    },
  );

  testWidgets(
    'movement outside the snap tolerance remains free near another object',
    (tester) async {
      await _pumpDesigner(tester, includeTarget: true);

      final field = _fieldWithText('Aisha');
      final target = _fieldWithText('Target');
      final before = tester.getCenter(field);
      final targetCenter = tester.getCenter(target);
      final pointerDelta = targetCenter - before + const Offset(20, 14);

      final gesture = await tester.startGesture(
        before,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(pointerDelta);
      await tester.pump();

      final after = tester.getCenter(field);
      expect(after.dx - before.dx, closeTo(pointerDelta.dx, 1));
      expect(after.dy - before.dy, closeTo(pointerDelta.dy, 1));
      expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('alignment-guides')), findsNothing);
    },
  );

  testWidgets('snaps the moving left edge to a reference edge', (tester) async {
    await _pumpDesigner(tester, includeTarget: true);

    final field = _fieldWithText('Aisha');
    final target = _fieldWithText('Target');
    final before = tester.getRect(field);
    final targetRect = tester.getRect(target);
    final gesture = await tester.startGesture(
      tester.getCenter(field),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(Offset(targetRect.left - before.left + 3, 0));
    await tester.pump();

    final after = tester.getRect(field);
    expect(after.left, closeTo(targetRect.left, 1));
    expect(after.top, closeTo(before.top, 1));
    expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('clears alignment guides when a drag is cancelled', (
    tester,
  ) async {
    await _pumpDesigner(tester, includeTarget: true);

    final field = _fieldWithText('Aisha');
    final target = _fieldWithText('Target');
    final before = tester.getCenter(field);
    final targetCenter = tester.getCenter(target);
    final gesture = await tester.startGesture(
      before,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(targetCenter - before + const Offset(3, 3));
    await tester.pump();
    expect(find.byKey(const ValueKey('alignment-guides')), findsOneWidget);

    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alignment-guides')), findsNothing);
  });

  for (final axis in ['horizontal', 'vertical']) {
    testWidgets('snaps to and measures balanced $axis spacing', (tester) async {
      await _pumpDesigner(tester, equalSpacingAxis: axis);

      final field = _fieldWithText('Aisha');
      final before = tester.getRect(field);
      final movement = axis == 'horizontal'
          ? const Offset(5.5, 0)
          : const Offset(0, 5.5);
      final gesture = await tester.startGesture(
        tester.getCenter(field),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(movement);
      await tester.pump();

      expect(find.byKey(const ValueKey('spacing-guides')), findsOneWidget);
      final after = tester.getRect(field);
      if (axis == 'horizontal') {
        expect(after.left - before.left, closeTo(5.5, 1));
      } else {
        expect(after.top - before.top, closeTo(5.5, 1));
      }

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('spacing-guides')), findsNothing);
    });
  }

  testWidgets('selection haptic fires only when entering a new snap axis', (
    tester,
  ) async {
    var selectionClicks = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate' &&
          call.arguments == 'HapticFeedbackType.selectionClick') {
        selectionClicks++;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pumpDesigner(tester, includeTarget: true);

    final field = _fieldWithText('Aisha');
    final target = _fieldWithText('Target');
    final before = tester.getCenter(field);
    final targetCenter = tester.getCenter(target);
    final gesture = await tester.startGesture(
      before,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(targetCenter - before + const Offset(3, 3));
    await tester.pump();

    expect(selectionClicks, 1);
    final snappedField = tester.widget<CertificateCanvasField>(field);
    expect(
      snappedField.selectionBorderColor,
      Theme.of(tester.element(field)).colorScheme.error,
    );

    await gesture.moveBy(const Offset(1, 0));
    await tester.pump();
    expect(selectionClicks, 1);
    await gesture.moveBy(const Offset(-1, 0));
    await tester.pump();
    expect(selectionClicks, 1);
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(selectionClicks, 1);
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(selectionClicks, 2);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('grid and spacing painters refresh when the canvas zooms', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpDesigner(tester, equalSpacingAxis: 'horizontal');

    final field = _fieldWithText('Aisha');
    final gesture = await tester.startGesture(
      tester.getCenter(field),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(5.5, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('spacing-guides')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Field snapped to alignment guides'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Equal spacing guides: 100 px'),
      findsOneWidget,
    );

    final gridFinder = find.byKey(const ValueKey('canvas-grid'));
    final spacingFinder = find.byKey(const ValueKey('spacing-guides'));
    final gridPainterBefore = tester.widget<CustomPaint>(gridFinder).painter;
    final spacingPainterBefore = tester
        .widget<CustomPaint>(spacingFinder)
        .painter;
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;
    controller.value = controller.value.clone()
      ..setEntry(0, 0, 1.5)
      ..setEntry(1, 1, 1.5);
    await tester.pump();

    expect(
      tester.widget<CustomPaint>(gridFinder).painter,
      isNot(same(gridPainterBefore)),
    );
    expect(
      tester.widget<CustomPaint>(spacingFinder).painter,
      isNot(same(spacingPainterBefore)),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets(
    'grid toggles without a visible label and zoom percent is hidden',
    (tester) async {
      final database = await _pumpDesigner(tester);

      final toggle = find.byKey(const ValueKey('toggle-grid'));
      expect(find.byKey(const ValueKey('canvas-grid')), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);

      await tester.tap(toggle);
      await tester.pump();
      expect(find.byKey(const ValueKey('canvas-grid')), findsNothing);
      expect(find.byTooltip('Show grid'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      final project = (await database.query(
        DatabaseTables.projects,
        where: {'id': 'project-1'},
      )).single;
      final settings = jsonDecode(project['settings_json']! as String) as Map;
      expect((settings['layout'] as Map)['grid_enabled'], isFalse);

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
      expect(find.byKey(const ValueKey('canvas-grid')), findsNothing);
      expect(find.byTooltip('Show grid'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('toggle-grid')));
      await tester.pump();
      expect(find.byKey(const ValueKey('canvas-grid')), findsOneWidget);
      expect(find.byTooltip('Hide grid'), findsOneWidget);
    },
  );
}

Finder _fieldWithText(String text) => find.byWidgetPredicate(
  (widget) => widget is CertificateCanvasField && widget.text == text,
);

Future<InMemoryAppDatabase> _pumpDesigner(
  WidgetTester tester, {
  bool includeTarget = false,
  String? equalSpacingAxis,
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
  final isBalancedSpacing = equalSpacingAxis != null;
  final horizontalSpacing = equalSpacingAxis == 'horizontal';
  final fieldX = !isBalancedSpacing
      ? 200.0
      : horizontalSpacing
      ? 390.0
      : 500.0;
  final fieldY = !isBalancedSpacing
      ? 200.0
      : horizontalSpacing
      ? 300.0
      : 390.0;
  final fieldWidth = isBalancedSpacing ? 100.0 : 500.0;
  final fieldHeight = 100.0;
  await database.insert(DatabaseTables.certificateFields, {
    'id': 'name-field',
    'project_id': 'project-1',
    'class_name': 'recipient_name',
    'source': 'recipient_name',
    'position_json': jsonEncode({
      'x': fieldX,
      'y': fieldY,
      'width': fieldWidth,
      'height': fieldHeight,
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
  if (isBalancedSpacing) {
    final beforeX = horizontalSpacing ? 200.0 : 500.0;
    final beforeY = horizontalSpacing ? 300.0 : 200.0;
    final afterX = horizontalSpacing ? 600.0 : 500.0;
    final afterY = horizontalSpacing ? 300.0 : 600.0;
    await _insertStaticField(
      database,
      now,
      id: 'before-field',
      text: 'Before',
      x: beforeX,
      y: beforeY,
    );
    await _insertStaticField(
      database,
      now,
      id: 'after-field',
      text: 'After',
      x: afterX,
      y: afterY,
    );
  }
  if (includeTarget) {
    await database.insert(DatabaseTables.certificateFields, {
      'id': 'target-field',
      'project_id': 'project-1',
      'class_name': '__static_text__',
      'source': '',
      'position_json': jsonEncode({
        'x': 700,
        'y': 400,
        'width': 200,
        'height': 100,
      }),
      'style_json': jsonEncode({
        'kind': 'static',
        'text': 'Target',
        'font_size': 28,
        'font_family': 'Cairo',
        'color': '#20332B',
        'alignment': 'left',
        'direction': 'ltr',
      }),
      'created_at': now,
      'updated_at': now,
    });
  }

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
      ),
    ),
  );
  await tester.pumpAndSettle();
  return database;
}

Future<void> _insertStaticField(
  InMemoryAppDatabase database,
  String now, {
  required String id,
  required String text,
  required double x,
  required double y,
}) async {
  await database.insert(DatabaseTables.certificateFields, {
    'id': id,
    'project_id': 'project-1',
    'class_name': '__static_text__',
    'source': '',
    'position_json': jsonEncode({'x': x, 'y': y, 'width': 100, 'height': 100}),
    'style_json': jsonEncode({
      'kind': 'static',
      'text': text,
      'font_size': 28,
      'font_family': 'Cairo',
      'color': '#20332B',
      'alignment': 'left',
      'direction': 'ltr',
    }),
    'created_at': now,
    'updated_at': now,
  });
}
