import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seeli/core/app_store.dart';
import 'package:seeli/core/date_text.dart';
import 'package:seeli/core/l10n.dart';
import 'package:seeli/core/models.dart';
import 'package:seeli/hybrid/hybrid_entry.dart';
import 'package:seeli/main.dart';
import 'package:seeli/ui/screens/auth_screens.dart';
import 'package:seeli/ui/screens/home_screen.dart';
import 'package:seeli/ui/screens/memories_screen.dart';
import 'package:seeli/ui/screens/profile_screens.dart';

void main() {
  group('L10n .strings parser', () {
    test('parses quoted pairs and unescapes newlines', () {
      const sample = '''
/* Header comment */
"hello" = "world";
// Line comment
"multi" = "line1\\nline2";
''';
      final map = L10n.parseStrings(sample);
      expect(map['hello'], 'world');
      expect(map['multi'], 'line1\nline2');
    });

    test('all 5 localization files exist, parse cleanly, and share keys', () {
      final tables = <String, Map<String, String>>{};
      for (final code in ['en', 'ja', 'ru', 'vi', 'zh']) {
        final file = File('assets/l10n/$code.strings');
        expect(file.existsSync(), isTrue, reason: '$code.strings missing');
        final map = L10n.parseStrings(file.readAsStringSync());
        expect(map.length, greaterThan(300), reason: '$code too few keys');
        expect(map.containsKey('whatsnew.live.title'), isTrue);
        expect(map.containsKey('whatsnew.live.body'), isTrue);
        for (final k in [
          'friend.report.confirm',
          'friend.block.confirm',
          'friend.remove.confirm',
        ]) {
          expect(map[k], contains('%@'), reason: '$code:$k missing %@');
        }
        tables[code] = map;
      }
      final enKeys = tables['en']!.keys.toSet();
      for (final code in ['ja', 'ru', 'vi', 'zh']) {
        expect(tables[code]!.keys.toSet(), enKeys, reason: '$code key mismatch');
      }
    });

    test('L10n placeholder formatting does not double-interpolate args', () async {
      // Directly exercise tr via L10n.shared table fallback with %s in arg
      final out = L10n.shared.tr('hello %1\$@ and %2\$@', ['%s', 'friend']);
      expect(out, 'hello %s and friend');
    });
  });

  group('Models', () {
    test('Audience.fromRaw falls back to circle for unknown values', () {
      expect(Audience.fromRaw('onlyMe'), Audience.onlyMe);
      expect(Audience.fromRaw('closeFriends'), Audience.closeFriends);
      expect(Audience.fromRaw('future_audience'), Audience.circle);
      expect(Audience.fromRaw(null), Audience.circle);
    });

    test('FriendInvite.parse handles seeli:// URL, 8-char code, and rejects bad', () {
      final fromUrl = FriendInvite.parse('seeli://add?c=ab12cd34&n=Tunna');
      expect(fromUrl, isNotNull);
      expect(fromUrl!.code, 'AB12CD34');
      expect(fromUrl.name, 'Tunna');

      final fromCode = FriendInvite.parse('xy98-zw76');
      expect(fromCode, isNotNull);
      expect(fromCode!.code, 'XY98ZW76');

      expect(FriendInvite.parse('bad'), isNull);
      expect(FriendInvite.parse('seeli://add?c=../../bad'), isNull);
    });

    test('UserAccount.initial handles emoji and leading whitespace safely', () {
      final emojiUser = UserAccount.fromJson({
        'id': 'u1',
        'name': '  🌸 Hana',
        'handle': 'hana',
      });
      expect(emojiUser.initial, '🌸');

      final emptyUser = UserAccount.fromJson({
        'id': 'u2',
        'name': '   ',
        'handle': 'empty',
      });
      expect(emptyUser.initial, '?');
    });

    test('SeeliRoute.routeKey distinguishes same-depth routes', () {
      expect(
        const ReunionRoute('a').routeKey,
        isNot(const ReunionRoute('b').routeKey),
      );
      expect(
        const FriendProfileRoute('f1').routeKey,
        isNot(const FriendProfileRoute('f2').routeKey),
      );
      expect(
        const ConnectRoute().routeKey,
        isNot(const MemoriesRoute().routeKey),
      );
    });

    test('Moment JSON roundtrip preserves fields', () {
      final json = {
        'id': 'm1',
        'note': 'Morning coffee',
        'audience': 'closeFriends',
        'createdAt': '2026-11-25T15:44:26Z',
        'revealAt': '2026-12-25T15:44:26Z',
        'commentCount': 3,
        'futureNote': 'Remember this',
      };
      final m = Moment.fromJson(json);
      expect(m.id, 'm1');
      expect(m.sharedWith, Audience.closeFriends);
      expect(m.commentCount, 3);
      expect(m.futureNote, 'Remember this');
      expect(m.toJson()['id'], 'm1');
    });
  });

  group('DateText & CJK', () {
    test('kanji converts numbers 0..99', () {
      expect(DateText.kanji(0), '〇');
      expect(DateText.kanji(8), '八');
      expect(DateText.kanji(10), '十');
      expect(DateText.kanji(18), '十八');
      expect(DateText.kanji(42), '四十二');
    });

    test('Japanese header uses Reiwa wareki', () {
      final dt = DateTime.utc(2026, 11, 18, 12, 0);
      final h = DateText.header(dt, lang: AppLanguage.ja);
      expect(h, contains('令和八年'));
    });

    test('isMostlyCJK distinguishes Japanese from Latin', () {
      expect('秋の風、静かな午後。'.isMostlyCJK, isTrue);
      expect('Morning light over the hill.'.isMostlyCJK, isFalse);
    });
  });

  group('AppStore & Reactive UI', () {
    test('forgetOncePhotos clears state without ConcurrentModificationError', () async {
      AppStore.shared.onceImages['p1'] = Uint8List.fromList([1, 2, 3]);
      AppStore.shared.onceLiveFiles['p1'] = '/tmp/nonexistent-seeli-test.mov';
      await AppStore.shared.forgetOncePhotos();
      expect(AppStore.shared.onceImages, isEmpty);
      expect(AppStore.shared.onceLiveFiles, isEmpty);
    });

    testWidgets('SeeliApp renders loading then LoginScreen', (tester) async {
      AppStore.shared.initialized = false;
      AppStore.shared.isLoggedIn = false;
      await tester.pumpWidget(const SeeliApp());
      expect(find.byType(SeeliApp), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      AppStore.shared.initialized = true;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      AppStore.shared.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('SEELI'), findsOneWidget);
    });

    testWidgets('HomeScreen, MemoriesScreen, and SettingsScreen rebuild on AppStore updates',
        (tester) async {
      AppStore.shared.initialized = true;
      AppStore.shared.isLoggedIn = true;
      AppStore.shared.moments = [];
      AppStore.shared.account = UserAccount.fromJson({
        'id': 'u1',
        'name': 'Alice',
        'handle': 'alice',
      });

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      expect(find.text('A'), findsOneWidget);

      AppStore.shared.updateAccount(UserAccount.fromJson({
        'id': 'u1',
        'name': 'Bob',
        'handle': 'bob',
      }));
      await tester.pump();
      expect(find.text('B'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: MemoriesScreen()));
      expect(find.text('memories.empty'), findsOneWidget);

      AppStore.shared.upsertMoment(Moment.fromJson({
        'id': 'm1',
        'note': 'Reactive memory',
        'audience': 'onlyMe',
        'createdAt': '2026-11-25T15:44:26Z',
        'revealAt': '2026-12-25T15:44:26Z',
      }));
      await tester.pump();
      expect(find.text('Reactive memory'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    test('HybridFeatureRegistry normalizes and resolves feature routes', () {
      expect(HybridFeatureRegistry.normalize('feature:memories'), 'memories');
      expect(HybridFeatureRegistry.normalize('/connect'), 'connect');
      expect(HybridFeatureRegistry.build('feature:memories'), isA<MemoriesScreen>());
      expect(HybridFeatureRegistry.build('settings'), isA<SettingsScreen>());
      expect(HybridFeatureRegistry.build('unknown'), isA<HomeScreen>());
    });
  });
}
