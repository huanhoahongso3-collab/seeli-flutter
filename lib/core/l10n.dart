import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage {
  vi('vi', 'Tiếng Việt', Locale('vi')),
  ja('ja', '日本語', Locale('ja')),
  en('en', 'English', Locale('en')),
  ru('ru', 'Русский', Locale('ru')),
  zh('zh', '中文', Locale('zh'));

  const AppLanguage(this.code, this.displayName, this.locale);
  final String code;
  final String displayName;
  final Locale locale;

  static AppLanguage fromCode(String? code) {
    for (final lang in AppLanguage.values) {
      if (lang.code == code) return lang;
    }
    return AppLanguage.vi;
  }
}

class L10n extends ChangeNotifier {
  static final L10n shared = L10n._();
  L10n._();

  static const _prefKey = 'seeli.language';
  final Map<AppLanguage, Map<String, String>> _tables = {};
  AppLanguage _language = AppLanguage.vi;

  AppLanguage get language => _language;

  Future<void> init() async {
    for (final lang in AppLanguage.values) {
      try {
        final raw = await rootBundle.loadString('assets/l10n/${lang.code}.strings');
        _tables[lang] = parseStrings(raw);
      } catch (_) {
        _tables[lang] = {};
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved != null) {
      _language = AppLanguage.fromCode(saved);
    } else {
      final sys = PlatformDispatcher.instance.locale.languageCode;
      _language = AppLanguage.values.any((l) => l.code == sys)
          ? AppLanguage.fromCode(sys)
          : AppLanguage.vi;
    }
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage lang) async {
    if (_language == lang) return;
    _language = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, lang.code);
    notifyListeners();
  }

  /// Translates a key, falling back to English, then the key itself.
  String tr(String key, [List<Object> args = const []]) {
    var template = _tables[_language]?[key] ?? _tables[AppLanguage.en]?[key] ?? key;
    if (args.isEmpty) return template;
    return _format(template, args);
  }

  static String _format(String template, List<Object> args) {
    var result = template;
    // Positional placeholders: %1$@, %1$s, %1$d
    for (var i = 0; i < args.length; i++) {
      final n = i + 1;
      result = result
          .replaceAll('%$n\$@', args[i].toString())
          .replaceAll('%$n\$s', args[i].toString())
          .replaceAll('%$n\$d', args[i].toString());
    }
    // Sequential placeholders: %@, %s, %d
    var idx = 0;
    result = result.replaceAllMapped(RegExp(r'%[@sd]'), (m) {
      if (idx < args.length) {
        return args[idx++].toString();
      }
      return m.group(0)!;
    });
    return result;
  }

  /// Parses an Apple `.strings` file (`"key" = "value";`).
  static Map<String, String> parseStrings(String content) {
    final map = <String, String>{};
    // Strip /* ... */ block comments outside quotes
    final cleaned = StringBuffer();
    var inQuote = false;
    var escaped = false;
    for (var i = 0; i < content.length; i++) {
      final c = content[i];
      if (inQuote) {
        cleaned.write(c);
        if (escaped) {
          escaped = false;
        } else if (c == '\\') {
          escaped = true;
        } else if (c == '"') {
          inQuote = false;
        }
      } else {
        if (c == '"') {
          inQuote = true;
          cleaned.write(c);
        } else if (c == '/' && i + 1 < content.length && content[i + 1] == '*') {
          final end = content.indexOf('*/', i + 2);
          if (end == -1) break;
          i = end + 1;
        } else if (c == '/' && i + 1 < content.length && content[i + 1] == '/') {
          final end = content.indexOf('\n', i + 2);
          if (end == -1) break;
          i = end;
        } else {
          cleaned.write(c);
        }
      }
    }

    final regex = RegExp(r'"((?:\\.|[^"\\])*)"\s*=\s*"((?:\\.|[^"\\])*)"\s*;');
    for (final match in regex.allMatches(cleaned.toString())) {
      final key = _unescape(match.group(1)!);
      final value = _unescape(match.group(2)!);
      map[key] = value;
    }
    return map;
  }

  static String _unescape(String s) {
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (s[i] == '\\' && i + 1 < s.length) {
        final next = s[i + 1];
        switch (next) {
          case 'n':
            out.write('\n');
          case 'r':
            out.write('\r');
          case 't':
            out.write('\t');
          case '"':
            out.write('"');
          case '\\':
            out.write('\\');
          default:
            out.write(next);
        }
        i++;
      } else {
        out.write(s[i]);
      }
    }
    return out.toString();
  }
}

String l10n(String key, [List<Object> args = const []]) => L10n.shared.tr(key, args);
