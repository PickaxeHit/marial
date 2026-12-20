import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'generated/app_localizations.dart';

export 'generated/app_localizations.dart';

class MarialL10n {
  MarialL10n._();

  static Locale _currentLocale = resolveSystemLocale();
  static AppLocalizations _current = lookupAppLocalizations(_currentLocale);

  static Locale get currentLocale => _currentLocale;
  static AppLocalizations get current => _current;

  static AppLocalizations of(BuildContext context) =>
      AppLocalizations.of(context);

  static Locale normalizeLocale(Locale locale) {
    final code = locale.languageCode.toLowerCase();
    if (code == 'zh') return const Locale('zh');
    return const Locale('en');
  }

  static void setCurrentLocale(Locale locale) {
    final normalized = normalizeLocale(locale);
    _currentLocale = normalized;
    _current = lookupAppLocalizations(normalized);
  }

  static Locale resolveSystemLocale() {
    for (final loc in ui.PlatformDispatcher.instance.locales) {
      final code = loc.languageCode.toLowerCase();
      if (code == 'zh') return const Locale('zh');
      if (code == 'en') return const Locale('en');
    }

    final envLocale = (Platform.environment['LC_ALL'] ??
            Platform.environment['LC_MESSAGES'] ??
            Platform.environment['LANG'] ??
            '')
        .trim()
        .toLowerCase();
    if (envLocale.isNotEmpty && envLocale != 'c' && envLocale != 'posix') {
      final base = envLocale.split(RegExp(r'[_.@]')).first;
      if (base == 'zh') return const Locale('zh');
      if (base == 'en') return const Locale('en');
    }

    return const Locale('en');
  }

  static String pickDesktopLocalized(
    Map<String, String> kv,
    String key,
    Locale locale,
  ) {
    final lang = locale.languageCode.toLowerCase();
    final country = locale.countryCode?.toUpperCase() ?? '';

    final candidates = <String>[
      if (country.isNotEmpty) '$key[${lang}_$country]',
      if (lang == 'zh' && country.isEmpty) '$key[zh_CN]',
      if (lang == 'en' && country.isEmpty) '$key[en_US]',
      '$key[$lang]',
      key,
    ];
    for (final k in candidates) {
      final val = kv[k];
      if (val != null && val.isNotEmpty) return val;
    }
    return '';
  }
}

class MarialLocaleController extends ChangeNotifier {
  MarialLocaleController() {
    _locale = MarialL10n.resolveSystemLocale();
    MarialL10n.setCurrentLocale(_locale);
  }

  String _preference = 'system';
  late Locale _locale;

  String get preference => _preference;
  Locale get locale => _locale;

  static String get _homeDir => Platform.environment['HOME'] ?? '/root';
  static String get _statePath => '$_homeDir/.local/state/marial/locale.json';

  Future<void> start() async {
    try {
      final file = File(_statePath);
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is Map && raw['preference'] is String) {
          final pref = (raw['preference'] as String).trim().toLowerCase();
          if (pref == 'system' || pref == 'zh' || pref == 'en') {
            _preference = pref;
          }
        }
      }
    } catch (_) {}
    _recomputeLocale(notify: true);
  }

  Future<void> setPreference(String pref) async {
    final normalized = pref.trim().toLowerCase();
    if (normalized != 'system' && normalized != 'zh' && normalized != 'en') {
      return;
    }
    if (_preference == normalized) return;
    _preference = normalized;
    _recomputeLocale(notify: true);
    try {
      final file = File(_statePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode({'preference': _preference}));
    } catch (_) {}
  }

  void handleSystemLocalesChanged() {
    if (_preference == 'system') {
      _recomputeLocale(notify: true);
    }
  }

  void _recomputeLocale({required bool notify}) {
    final next = switch (_preference) {
      'zh' => const Locale('zh'),
      'en' => const Locale('en'),
      _ => MarialL10n.resolveSystemLocale(),
    };
    final changed = next != _locale;
    _locale = next;
    MarialL10n.setCurrentLocale(next);
    if (notify && changed) {
      notifyListeners();
    }
  }
}
