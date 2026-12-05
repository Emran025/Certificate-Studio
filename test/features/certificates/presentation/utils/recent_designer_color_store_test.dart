import 'package:certificate_studio/features/certificates/presentation/utils/recent_designer_color_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('normalizeDesignerHex', () {
    test('normalizes short and full HEX values to uppercase RGB', () {
      expect(normalizeDesignerHex(' #abc '), '#AABBCC');
      expect(normalizeDesignerHex('a1b2c3'), '#A1B2C3');
      expect(normalizeDesignerHex('#00ff10'), '#00FF10');
    });

    test('rejects malformed values', () {
      for (final value in [
        '',
        '#12',
        '#1234',
        '#1234567',
        '#12xz89',
        'abc#def',
        '##abcdef',
      ]) {
        expect(normalizeDesignerHex(value), isNull, reason: value);
      }
    });
  });

  group('RecentDesignerColorStore', () {
    test('loads an empty list and persists newly applied colors', () async {
      final store = RecentDesignerColorStore();
      expect(await store.read(), isEmpty);
      expect(await store.add('#12abef'), ['#12ABEF']);
      expect(await store.read(), ['#12ABEF']);
    });

    test('persists transparent as a distinct recent color', () async {
      final store = RecentDesignerColorStore();

      expect(await store.add(RecentDesignerColorStore.transparentColor), [
        RecentDesignerColorStore.transparentColor,
      ]);
      expect(await store.read(), [RecentDesignerColorStore.transparentColor]);
    });

    test('moves a duplicate to the front after normalizing it', () async {
      final store = RecentDesignerColorStore();
      await store.add('#112233');
      await store.add('#445566');

      expect(await store.add('112233'), ['#112233', '#445566']);
    });

    test(
      'serializes concurrent additions with the last applied color first',
      () async {
        final store = RecentDesignerColorStore();

        await Future.wait([store.add('#112233'), store.add('#445566')]);

        expect(await store.read(), ['#445566', '#112233']);
      },
    );

    test('clearing and applying starts a fresh recent-color history', () async {
      final store = RecentDesignerColorStore();
      await store.add('#112233');
      await store.add('#445566');

      expect(await store.add('#AABBCC', clearPrevious: true), ['#AABBCC']);
      expect(await store.read(), ['#AABBCC']);
    });

    test(
      'read normalizes and persists malformed or duplicate stored entries',
      () async {
        SharedPreferences.setMockInitialValues({
          RecentDesignerColorStore.preferenceKey: [
            '#abc',
            '#AABBCC',
            'not-a-color',
            '#1234567',
            'a1b2c3',
          ],
        });
        final store = RecentDesignerColorStore();

        expect(await store.read(), ['#AABBCC', '#A1B2C3']);
        final preferences = await SharedPreferences.getInstance();
        expect(
          preferences.getStringList(RecentDesignerColorStore.preferenceKey),
          ['#AABBCC', '#A1B2C3'],
        );
      },
    );

    test('keeps only the ten newest distinct colors', () async {
      final store = RecentDesignerColorStore();
      for (var index = 0; index < 12; index++) {
        final hex = '#${index.toRadixString(16).padLeft(6, '0')}';
        await store.add(hex);
      }

      expect(
        (await store.read()).length,
        RecentDesignerColorStore.maximumColors,
      );
      expect((await store.read()).first, '#00000B');
      expect((await store.read()).last, '#000002');
    });

    test(
      'ignores invalid additions and clear removes the stored list',
      () async {
        final store = RecentDesignerColorStore();
        await store.add('#AABBCC');
        expect(await store.add('#bad!'), ['#AABBCC']);
        await store.clear();
        expect(await store.read(), isEmpty);
      },
    );
  });
}
