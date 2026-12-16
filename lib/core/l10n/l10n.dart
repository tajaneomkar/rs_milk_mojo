import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../utils/dates.dart';
import 'strings_bills.dart';
import 'strings_common.dart';
import 'strings_cows.dart';
import 'strings_customers.dart';
import 'strings_expenses.dart';
import 'strings_milk.dart';
import 'strings_reports.dart';

/// App translations: English, Marathi (default) and Hindi.
///
/// Every string is defined once as `key: [English, Marathi, Hindi]`, so no
/// language can be forgotten for a key.
class L10n {
  L10n(this.languageCode) : _index = _indexOf(languageCode);

  final String languageCode;
  final int _index;

  static const supportedLocales = [Locale('mr'), Locale('hi'), Locale('en')];
  static const languages = ['mr', 'hi', 'en'];

  static int _indexOf(String code) => code == 'mr' ? 1 : (code == 'hi' ? 2 : 0);

  static final Map<String, List<String>> _all = {
    ...commonStrings,
    ...customerStrings,
    ...milkStrings,
    ...billStrings,
    ...cowStrings,
    ...expenseStrings,
    ...reportStrings,
  };

  static L10n of(BuildContext context) =>
      Localizations.of<L10n>(context, L10n) ?? L10n('mr');

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// Translation for [key]. `{name}` placeholders are replaced from [args].
  String t(String key, [Map<String, Object?> args = const {}]) {
    final values = _all[key];
    if (values == null) {
      assert(() {
        debugPrint('Missing translation key: $key');
        return true;
      }());
      return key;
    }
    var s = values[_index];
    if (args.isNotEmpty) {
      args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    }
    return s;
  }

  /// Whether a translation exists (used to show friendly errors).
  static bool has(String key) => _all.containsKey(key);

  static const _months = [
    [
      'January', 'February', 'March', 'April', 'May', 'June', 'July', //
      'August', 'September', 'October', 'November', 'December',
    ],
    [
      'जानेवारी', 'फेब्रुवारी', 'मार्च', 'एप्रिल', 'मे', 'जून', 'जुलै', //
      'ऑगस्ट', 'सप्टेंबर', 'ऑक्टोबर', 'नोव्हेंबर', 'डिसेंबर',
    ],
    [
      'जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', //
      'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर',
    ],
  ];

  static const _shortMonthsEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const _weekdays = [
    [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ],
    ['सोमवार', 'मंगळवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार'],
    ['सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार'],
  ];

  String monthName(int month) => _months[_index][month - 1];

  String shortMonthName(int month) =>
      _index == 0 ? _shortMonthsEn[month - 1] : _months[_index][month - 1];

  /// "December 2026"
  String monthYear(Month m) => '${monthName(m.month)} ${m.year}';

  /// "16 Dec"
  String dayMonth(DateTime d) => '${d.day} ${shortMonthName(d.month)}';

  /// "16 Dec 2026"
  String date(DateTime d) => '${d.day} ${shortMonthName(d.month)} ${d.year}';

  String dateKey(String key) => date(Dates.parse(key));

  /// "Wednesday, 16 December 2026"
  String longDate(DateTime d) =>
      '${_weekdays[_index][d.weekday - 1]}, ${d.day} ${monthName(d.month)} ${d.year}';

  String weekday(DateTime d) => _weekdays[_index][d.weekday - 1];
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  bool isSupported(Locale locale) =>
      L10n.languages.contains(locale.languageCode);

  @override
  Future<L10n> load(Locale locale) =>
      SynchronousFuture<L10n>(L10n(locale.languageCode));

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

extension L10nContext on BuildContext {
  L10n get l10n => L10n.of(this);

  String tr(String key, [Map<String, Object?> args = const {}]) =>
      L10n.of(this).t(key, args);
}
