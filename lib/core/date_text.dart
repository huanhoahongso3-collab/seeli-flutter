import 'package:intl/intl.dart';
import 'l10n.dart';

/// Date formatting with Japanese newspaper flavour (kanji numerals, wareki)
/// and natural Vietnamese, English, Russian, Chinese formats.
class DateText {
  static const _kanjiDigits = ['〇', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

  static String kanji(int n) {
    if (n < 0) return n.toString();
    if (n < 10) return _kanjiDigits[n];
    if (n < 100) {
      final tens = n ~/ 10;
      final ones = n % 10;
      final tensPart = tens == 1 ? '十' : '${_kanjiDigits[tens]}十';
      return tensPart + (ones == 0 ? '' : _kanjiDigits[ones]);
    }
    return n
        .toString()
        .split('')
        .map((ch) => _kanjiDigits[int.parse(ch)])
        .join();
  }

  static (String, int) _wareki(DateTime d) {
    final date = DateTime(d.year, d.month, d.day);
    if (!date.isBefore(DateTime(2019, 5, 1))) {
      return ('令和', d.year - 2018);
    }
    return ('平成', d.year - 1988);
  }

  static String _capFirst(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String header(DateTime dt, {AppLanguage? lang}) {
    final d = dt.toLocal();
    final l = lang ?? L10n.shared.language;
    switch (l) {
      case AppLanguage.ja:
        final (era, year) = _wareki(d);
        final y = year == 1 ? '元' : kanji(year);
        return '$era${y}年${kanji(d.month)}月${kanji(d.day)}日';
      case AppLanguage.vi:
        final weekday = DateFormat('EEEE', 'vi').format(d);
        return _capFirst('$weekday, ${d.day} tháng ${d.month}, ${d.year}');
      case AppLanguage.en:
        return DateFormat('EEEE, MMM d, yyyy', 'en').format(d);
      case AppLanguage.ru:
        final s = DateFormat('EEEE, d MMMM yyyy', 'ru').format(d);
        return _capFirst(s);
      case AppLanguage.zh:
        return DateFormat('yyyy年M月d日 EEEE', 'zh').format(d);
    }
  }

  static String stamp(DateTime dt, {AppLanguage? lang}) {
    final d = dt.toLocal();
    final l = lang ?? L10n.shared.language;
    switch (l) {
      case AppLanguage.ja:
        final ampm = d.hour < 12 ? '午前' : '午後';
        final minute = d.minute == 0 ? '' : '${kanji(d.minute)}分';
        return '${kanji(d.month)}月${kanji(d.day)}日 $ampm${kanji(d.hour % 12)}時$minute';
      case AppLanguage.vi:
        return '${d.day} tháng ${d.month} · ${_two(d.hour)}:${_two(d.minute)}';
      case AppLanguage.en:
        return '${DateFormat('MMM d', 'en').format(d)} · ${_two(d.hour)}:${_two(d.minute)}';
      case AppLanguage.ru:
        return '${DateFormat('d MMM', 'ru').format(d)} · ${_two(d.hour)}:${_two(d.minute)}';
      case AppLanguage.zh:
        return '${d.month}月${d.day}日 · ${_two(d.hour)}:${_two(d.minute)}';
    }
  }

  static String long(DateTime dt, {AppLanguage? lang}) {
    final d = dt.toLocal();
    final l = lang ?? L10n.shared.language;
    switch (l) {
      case AppLanguage.ja:
      case AppLanguage.zh:
        return '${d.year}年${d.month}月${d.day}日';
      case AppLanguage.vi:
        return '${d.day} tháng ${d.month}, ${d.year}';
      case AppLanguage.en:
        return DateFormat('MMMM d, yyyy', 'en').format(d);
      case AppLanguage.ru:
        return DateFormat('d MMMM yyyy', 'ru').format(d);
    }
  }

  static String monthTitle(int year, int month, {AppLanguage? lang}) {
    final l = lang ?? L10n.shared.language;
    switch (l) {
      case AppLanguage.ja:
      case AppLanguage.zh:
        return '$year年 $month月';
      case AppLanguage.vi:
        return 'Tháng $month, $year';
      case AppLanguage.en:
      case AppLanguage.ru:
        final s = DateFormat('LLLL yyyy', l.code).format(DateTime(year, month, 1));
        return _capFirst(s);
    }
  }

  static int daysAgo(DateTime dt, [DateTime? now]) {
    final a = dt.toLocal();
    final b = (now ?? DateTime.now()).toLocal();
    final da = DateTime(a.year, a.month, a.day);
    final db = DateTime(b.year, b.month, b.day);
    return db.difference(da).inDays;
  }

  static String relative(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inSeconds < 60) return l10n('time.just_now');
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return stamp(dt);
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}

extension CjkTextCheck on String {
  bool get isMostlyCJK {
    if (isEmpty) return false;
    int letters = 0;
    int cjk = 0;
    for (final rune in runes) {
      if (_isWhitespaceOrPunctuation(rune)) continue;
      letters++;
      if ((rune >= 0x3040 && rune <= 0x30FF) ||
          (rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x3400 && rune <= 0x4DBF) ||
          (rune >= 0xFF66 && rune <= 0xFF9F)) {
        cjk++;
      }
    }
    if (letters == 0) return false;
    return cjk / letters > 0.5;
  }

  static bool _isWhitespaceOrPunctuation(int r) {
    if (r == 0x20 || r == 0x09 || r == 0x0A || r == 0x0D || r == 0x3000) {
      return true;
    }
    const punct = '.,!?;:\'"()-–—[]{}「」『』（）【】、。・…〜～';
    return punct.runes.contains(r);
  }
}
