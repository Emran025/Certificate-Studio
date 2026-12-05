import 'package:certificate_studio/config/localization/app_localizations.dart';
import 'package:certificate_studio/features/certificates/presentation/screens/certificate_designer_screen.dart';
import 'package:certificate_studio/features/certificates/presentation/utils/recent_designer_color_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('new color-picker controls have Arabic translations', () {
    const localizations = AppLocalizations(Locale('ar'));
    expect(localizations.text('Cancel'), 'إلغاء');
    expect(localizations.text('Increase saturation'), 'زيادة التشبّع');
    expect(localizations.text('Decrease brightness'), 'تقليل السطوع');
  });

  testWidgets('recent swatches select colors without an Automatic row', (
    tester,
  ) async {
    String? applied;
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#ABCDEF',
        recentColors: const ['#123456', '#654321'],
        onApplied: (hex) => applied = hex,
      ),
    );

    expect(
      find.byKey(const ValueKey('designer-color-automatic')),
      findsNothing,
    );
    await tester.tap(find.bySemanticsLabel('Select color #123456'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-color-apply')));
    await tester.pump();
    expect(applied, '#123456');
  });

  testWidgets('top controls are compact icons and the palette is denser', (
    tester,
  ) async {
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#20332B',
        recentColors: const [],
        onApplied: (_) {},
      ),
    );

    final hex = find.byKey(const ValueKey('designer-color-hex'));
    final moreColors = find.byKey(const ValueKey('designer-color-more'));
    final eyedropper = find.byKey(const ValueKey('designer-color-eyedropper'));
    final hexRect = tester.getRect(hex);
    final moreRect = tester.getRect(moreColors);
    final eyedropperRect = tester.getRect(eyedropper);

    expect(hexRect.right, lessThanOrEqualTo(moreRect.left));
    expect(moreRect.right, lessThanOrEqualTo(eyedropperRect.left));
    expect((hexRect.center.dy - moreRect.center.dy).abs(), lessThan(4));
    expect((hexRect.center.dy - eyedropperRect.center.dy).abs(), lessThan(4));
    expect(find.byTooltip('More colors'), findsOneWidget);
    expect(find.byTooltip('Pick from design'), findsOneWidget);
    expect(find.text('More colors'), findsNothing);
    expect(find.text('Pick from design'), findsNothing);

    final standardColors = tester.widget<Wrap>(
      find.byKey(const ValueKey('designer-color-standard-palette')),
    );
    expect(standardColors.children.length, 24);

    final palette = tester.widget<GridView>(
      find.byKey(const ValueKey('designer-color-palette')),
    );
    expect(
      (palette.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      greaterThanOrEqualTo(9),
    );
    expect(
      (palette.childrenDelegate as SliverChildListDelegate).children.length,
      126,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('HEX input validation gates apply and apply commits the draft', (
    tester,
  ) async {
    String? applied;
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#20332B',
        recentColors: const [],
        onApplied: (hex) => applied = hex,
      ),
    );

    final hexField = find.byKey(const ValueKey('designer-color-hex'));
    await tester.enterText(hexField, '#12');
    await tester.pump();
    final apply = tester.widget<FilledButton>(
      find.byKey(const ValueKey('designer-color-apply')),
    );
    expect(apply.onPressed, isNull);
    expect(find.textContaining('Enter a valid HEX'), findsOneWidget);

    await tester.enterText(hexField, '#a1b2c3');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-color-apply')));
    await tester.pump();
    expect(applied, '#A1B2C3');
  });

  testWidgets('cancel discards the draft without applying it', (tester) async {
    String? applied;
    var cancels = 0;
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#20332B',
        recentColors: const [],
        onApplied: (hex) => applied = hex,
        onCancelled: () => cancels++,
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('designer-color-hex')),
      '#AABBCC',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('designer-color-cancel')));
    await tester.pump();

    expect(applied, isNull);
    expect(cancels, 1);
  });

  testWidgets('picker fits a narrow viewport without layout overflow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(220, 240);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#20332B',
        recentColors: const [],
        onApplied: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    final panel = tester.getRect(
      find.byKey(const ValueKey('designer-color-picker')),
    );
    expect(panel.width, lessThanOrEqualTo(196));
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.right, lessThanOrEqualTo(220));
    expect(panel.bottom, lessThanOrEqualTo(240));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clear recent colors is staged until Apply', (tester) async {
    await tester.pumpWidget(
      _PickerHarness(
        currentHex: '#20332B',
        recentColors: const ['#123456'],
        onApplied: (_) {},
      ),
    );

    await tester.tap(find.byTooltip('Clear recent colors'));
    await tester.pump();
    expect(
      find.textContaining('Recent colors will be cleared when you apply.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('designer-color-cancel')));
    await tester.pump();
    expect(find.bySemanticsLabel('Select color #123456'), findsOneWidget);
  });

  testWidgets(
    'advanced dialog edits HEX and RGB and rejects out-of-range RGB',
    (tester) async {
      String? selected;
      await tester.pumpWidget(
        _AdvancedPickerHarness(onSelected: (hex) => selected = hex),
      );
      await tester.tap(find.byKey(const ValueKey('open-advanced-color')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('advanced-color-hex')),
        '#12',
      );
      await tester.pump();
      final useButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('advanced-color-use')),
      );
      expect(useButton.onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('advanced-color-rgb-0')),
        '256',
      );
      await tester.pump();
      expect(find.textContaining('whole number from 0 to 255'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('advanced-color-use')),
            )
            .onPressed,
        isNull,
      );

      await tester.enterText(
        find.byKey(const ValueKey('advanced-color-rgb-0')),
        '255',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('advanced-color-use')));
      await tester.pumpAndSettle();
      expect(selected, '#FF2233');
    },
  );

  testWidgets('HSV canvas gesture updates the advanced color', (tester) async {
    String? selected;
    await tester.pumpWidget(
      _AdvancedPickerHarness(onSelected: (hex) => selected = hex),
    );
    await tester.tap(find.byKey(const ValueKey('open-advanced-color')));
    await tester.pumpAndSettle();

    final original = tester
        .widget<TextField>(find.byKey(const ValueKey('advanced-color-hex')))
        .controller!
        .text;
    final saturationValue = find.bySemanticsLabel('Saturation and brightness');
    await tester.tapAt(
      tester.getTopLeft(saturationValue) + const Offset(20, 20),
    );
    await tester.pump();
    final updated = tester
        .widget<TextField>(find.byKey(const ValueKey('advanced-color-hex')))
        .controller!
        .text;
    expect(updated, isNot(original));

    await tester.tap(find.byKey(const ValueKey('advanced-color-use')));
    await tester.pumpAndSettle();
    expect(selected, updated);
  });

  testWidgets('HSV controls expose semantics and respond to arrow keys', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_AdvancedPickerHarness(onSelected: (_) {}));
    await tester.tap(find.byKey(const ValueKey('open-advanced-color')));
    await tester.pumpAndSettle();

    expect(
      find.semantics.byAction(SemanticsAction.increase),
      findsAtLeastNWidgets(2),
    );
    final hexField = find.byKey(const ValueKey('advanced-color-hex'));
    final initial = tester.widget<TextField>(hexField).controller!.text;
    await tester.tap(find.byKey(const ValueKey('advanced-color-sv-control')));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tester.widget<TextField>(hexField).controller!.text, isNot(initial));
    semantics.dispose();
  });

  testWidgets('advanced editor scrolls on a short screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 240);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_AdvancedPickerHarness(onSelected: (_) {}));
    await tester.tap(find.byKey(const ValueKey('open-advanced-color')));
    await tester.pumpAndSettle();

    final scrollViewport = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(SingleChildScrollView),
    );
    expect(tester.getRect(scrollViewport.first).height, lessThan(240));
    final blueField = find.byKey(const ValueKey('advanced-color-rgb-2'));
    await tester.ensureVisible(blueField);
    await tester.pumpAndSettle();
    expect(blueField, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _PickerHarness extends StatefulWidget {
  const _PickerHarness({
    required this.currentHex,
    required this.recentColors,
    required this.onApplied,
    this.onCancelled,
  });

  final String currentHex;
  final List<String> recentColors;
  final ValueChanged<String> onApplied;
  final VoidCallback? onCancelled;

  @override
  State<_PickerHarness> createState() => _PickerHarnessState();
}

class _PickerHarnessState extends State<_PickerHarness> {
  late final TextEditingController _hexController = TextEditingController(
    text: widget.currentHex,
  );
  late String _draftHex = widget.currentHex;
  String? _error;
  bool _recentColorsCleared = false;

  List<String> get _visibleRecentColors =>
      _recentColorsCleared ? const [] : widget.recentColors;

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _select(String hex) {
    setState(() {
      _draftHex = hex;
      _error = null;
      _hexController.text = hex;
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: DesignerColorPickerPanel(
          title: 'Text color',
          draftHex: _draftHex,
          recentColors: _visibleRecentColors,
          recentColorsCleared: _recentColorsCleared,
          hexController: _hexController,
          hexError: _error,
          canApply:
              _error == null &&
              normalizeDesignerHex(_hexController.text) != null,
          canClear: false,
          onSelectColor: _select,
          onHexChanged: (raw) {
            final normalized = normalizeDesignerHex(raw);
            setState(() {
              if (normalized == null) {
                _error = 'Enter a valid HEX color such as #1A2B3C.';
              } else {
                _draftHex = normalized;
                _error = null;
              }
            });
          },
          onClearRecent: () => setState(() => _recentColorsCleared = true),
          onMoreColors: () {},
          onPickFromCanvas: () {},
          onApply: () => widget.onApplied(_draftHex),
          onCancel: () {
            setState(() => _recentColorsCleared = false);
            widget.onCancelled?.call();
          },
          onClearColor: () {},
        ),
      ),
    ),
  );
}

class _AdvancedPickerHarness extends StatefulWidget {
  const _AdvancedPickerHarness({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  State<_AdvancedPickerHarness> createState() => _AdvancedPickerHarnessState();
}

class _AdvancedPickerHarnessState extends State<_AdvancedPickerHarness> {
  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            key: const ValueKey('open-advanced-color'),
            onPressed: () async {
              final selected = await showDialog<String>(
                context: context,
                builder: (_) =>
                    AdvancedDesignerColorDialog(initialHex: '#112233'),
              );
              if (selected != null) widget.onSelected(selected);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
}
