import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:seeli/core/app_store.dart';
import 'package:seeli/core/date_text.dart';
import 'package:seeli/core/l10n.dart';
import 'package:seeli/core/models.dart';
import 'package:seeli/main.dart';
import 'package:seeli/ui/screens/auth_screens.dart';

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

    test('all 5 localization files exist and parse cleanly', () {
      for (final code in ['en', 'ja', 'ru', 'vi', 'zh']) {
        final file = File('assets/l10n/$code.strings');
        expect(file.existsSync(), isTrue, reason: '$code.strings missing');
        final map = L10n.parseStrings(file.readAsStringSync());
        expect(map.length, greaterThan(300), reason: '$code too few keys');
      }
    });
  });

  group('Models', () {
    test('Audience.fromRaw falls back to circle for unknown values', () {
      expect(Audience.fromRaw('onlyMe'), Audience.onlyMe);
      expect(Audience.fromRaw('closeFriends'), Audience.closeFriends);
      expect(Audience.fromRaw('future_audience'), Audience.circle);
      expect(Audience.fromRaw(null), Audience.circle);
    });

    test('FriendInvite.parse handles seeli:// URL and 8-char code', () {
      final fromUrl = FriendInvite.parse('seeli://add?c=ab12cd34&n=Tunna');
      expect(fromUrl, isNotNull);
      expect(fromUrl!.code, 'AB12CD34');
      expect(fromUrl.name, 'Tunna');

      final fromCode = FriendInvite.parse('xy98-zw76');
      expect(fromCode, isNotNull);
      expect(fromCode!.code, 'XY98ZW76');

      expect(FriendInvite.parse('bad'), isNull);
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
}
