import 'dart:convert';

import 'package:certificate_studio/config/localization/app_localizations.dart';
import 'package:certificate_studio/core/database/app_database.dart';
import 'package:certificate_studio/core/database/database_tables.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:certificate_studio/features/certificates/presentation/widgets/certificate_canvas_visual.dart';
import 'package:certificate_studio/shared/themes/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'shows properties as a scrollable bottom bar instead of an end drawer on small screens',
    (tester) async {
      await _pumpDesigner(tester, surfaceSize: const Size(360, 860));

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.endDrawer, isNull);
      expect(scaffold.drawer, isNotNull);

      final bottomBar = find.byKey(
        const ValueKey('designer-properties-bottom-bar'),
      );
      expect(bottomBar, findsOneWidget);
      expect(
        find.text('Select a field to edit its properties.'),
        findsOneWidget,
      );
      expect(tester.getRect(bottomBar).bottom, greaterThan(700));

      await tester.tap(find.text('Aisha'));
      await tester.pumpAndSettle();

      final scrollView = find.byKey(
        const ValueKey('designer-properties-bottom-bar-scroll'),
      );
      expect(scrollView, findsOneWidget);
      expect(
        tester.widget<SingleChildScrollView>(scrollView).scrollDirection,
        Axis.horizontal,
      );

      // Every property group is reachable by scrolling the bottom bar.
      final expectedKeys = <Key>[
        const ValueKey('designer-position-size'),
        const ValueKey('designer-color-input'),
        const ValueKey('name-field-font-size'),
        const ValueKey('designer-font-size-decrease'),
        const ValueKey('designer-font-size-increase'),
        const ValueKey('designer-vertical-alignment'),
        const ValueKey('designer-text-case'),
        const ValueKey('designer-clear-formatting'),
        const ValueKey('designer-clear-card-formatting'),
        const ValueKey('designer-text-background-color-input'),
        const ValueKey('designer-card-background-color-input'),
      ];
      for (final key in expectedKeys) {
        expect(find.byKey(key), findsOneWidget);
      }

      // Scroll to the end of the bar and toggle bold formatting.
      final boldButton = find.byTooltip('Bold');
      await tester.ensureVisible(boldButton);
      await tester.pumpAndSettle();
      await tester.tap(boldButton);
      await tester.pumpAndSettle();

      final canvasField = tester.widget<CertificateCanvasField>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CertificateCanvasField && widget.text == 'Aisha',
        ),
      );
      expect(canvasField.bold, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'includes static text and QR properties in the bottom bar and can hide/reopen it',
    (tester) async {
      await _pumpDesigner(
        tester,
        surfaceSize: const Size(390, 844),
        includeStaticAndQr: true,
      );

      await tester.tap(find.text('Certificate Title'));
      await tester.pumpAndSettle();

      final staticInput = find.byKey(const ValueKey('static-field-text'));
      expect(staticInput, findsOneWidget);
      await tester.ensureVisible(staticInput);
      await tester.enterText(staticInput, 'Updated Title');
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CertificateCanvasField &&
              widget.text == 'Updated Title',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is CertificateCanvasField && widget.qr,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('designer-position-size')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('designer-card-background-color-input')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('designer-color-input')), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('designer-properties-panel-toggle')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar')),
        findsNothing,
      );

      final reopen = find.byKey(
        const ValueKey('designer-properties-panel-reopen'),
      );
      expect(reopen, findsOneWidget);
      await tester.tap(reopen);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keeps properties as a side panel rather than a bottom bar on desktop widths',
    (tester) async {
      await _pumpDesigner(tester, surfaceSize: const Size(1280, 900));

      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar')),
        findsNothing,
      );
      expect(
        find.text('Select a field to edit its properties.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders the scrollable bottom properties bar cleanly in Arabic RTL on small screens',
    (tester) async {
      await _pumpDesigner(
        tester,
        surfaceSize: const Size(360, 860),
        locale: const Locale('ar'),
      );

      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar')),
        findsOneWidget,
      );
      await tester.tap(find.text('Aisha'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('designer-properties-bottom-bar-scroll')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('designer-card-background-color-input')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'toggles Bold cleanly on desktop and bottom bar in Arabic RTL with AppTheme',
    (tester) async {
      for (final size in [const Size(1280, 900), const Size(390, 844)]) {
        await _pumpDesigner(
          tester,
          surfaceSize: size,
          locale: const Locale('ar'),
          theme: AppTheme.light,
          screenKey: ValueKey(size),
        );

        await tester.tap(find.text('Aisha').last);
        await tester.pumpAndSettle();

        final boldButton = find.byTooltip('عريض');
        await tester.ensureVisible(boldButton);
        await tester.pumpAndSettle();
        await tester.tapAt(
          tester.getCenter(boldButton),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();

        Text canvasText() => tester.widget<Text>(
          find.descendant(
            of: find.byType(CertificateCanvasField),
            matching: find.text('Aisha'),
          ),
        );

        expect(canvasText().style?.fontWeight, FontWeight.bold);
        expect(tester.takeException(), isNull);

        await tester.tapAt(
          tester.getCenter(boldButton),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(canvasText().style?.fontWeight, FontWeight.normal);
        expect(tester.takeException(), isNull);
      }
    },
  );
}

Future<void> _pumpDesigner(
  WidgetTester tester, {
  required Size surfaceSize,
  bool includeStaticAndQr = false,
  Locale? locale,
  ThemeData? theme,
  Key? screenKey,
}) async {
  final database = InMemoryAppDatabase();
  await database.open();
  final now = DateTime.utc(2026, 12, 5).toIso8601String();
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
  if (includeStaticAndQr) {
    await database.insert(DatabaseTables.certificateFields, {
      'id': 'static-field',
      'project_id': 'project-1',
      'class_name': '__static_text__',
      'source': '',
      'position_json': jsonEncode({
        'x': 200,
        'y': 400,
        'width': 420,
        'height': 80,
      }),
      'style_json': jsonEncode({
        'kind': 'static',
        'text': 'Certificate Title',
        'font_size': 28,
        'font_family': 'Cairo',
        'color': '#20332B',
        'alignment': 'left',
        'direction': 'ltr',
      }),
      'created_at': now,
      'updated_at': now,
    });
    await database.insert(DatabaseTables.certificateFields, {
      'id': 'qr-field',
      'project_id': 'project-1',
      'class_name': 'qr_code',
      'source': '',
      'position_json': jsonEncode({
        'x': 100,
        'y': 520,
        'width': 220,
        'height': 220,
      }),
      'style_json': jsonEncode({
        'kind': 'qr',
        'font_size': 0,
        'color': '#000000',
      }),
      'created_at': now,
      'updated_at': now,
    });
  }

  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = surfaceSize;
  addTearDown(() async {
    tester.view.reset();
    await database.close();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: CertificateDesignerScreen(
        key: screenKey,
        database: database,
        projectId: 'project-1',
        projectName: 'Demo project',
      ),
    ),
  );
  await tester.pumpAndSettle();
}
