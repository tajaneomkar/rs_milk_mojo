import 'package:intl/intl.dart';

/// Pure integer arithmetic and formatting utilities for Dairy Ledger.
///
/// All money values are stored as integer paise (1 INR = 100 paise).
/// All milk quantities are stored as integer millilitres (1 L = 1000 mL).
class DairyMath {
  DairyMath._();

  /// Computes line charge in integer paise using half-up rounding to nearest paisa.
  ///
  /// Formula: `(millilitres * ratePerLitrePaise + 500) ~/ 1000`.
  /// Example: 500 mL at Rs 65.01/L (6501 paise) -> (3250500 + 500) ~/ 1000 = 3251 paise.
  static int lineChargePaise({
    required int millilitres,
    required int ratePerLitrePaise,
  }) {
    if (millilitres < 0 || ratePerLitrePaise < 0) {
      throw ArgumentError(
        'Quantity ($millilitres mL) and rate ($ratePerLitrePaise paise) must be non-negative.',
      );
    }
    if (millilitres == 0 || ratePerLitrePaise == 0) return 0;
    return (millilitres * ratePerLitrePaise + 500) ~/ 1000;
  }

  /// Parses a user-entered rupee string (e.g. "65.50" or "65") into integer paise.
  static int? parseRupeesToPaise(String raw) {
    final cleaned = raw.trim().replaceAll(',', '').replaceAll('₹', '');
    if (cleaned.isEmpty) return null;
    final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(cleaned);
    if (match == null) return null;
    final negative = match.group(1) == '-';
    final whole = int.parse(match.group(2)!);
    final fracRaw = match.group(3) ?? '';
    final padded = fracRaw.padRight(3, '0');
    final twoDigits = int.parse(padded.substring(0, 2));
    final thirdDigit = int.parse(padded.substring(2, 3));
    final roundedTwo = thirdDigit >= 5 ? twoDigits + 1 : twoDigits;
    final total = whole * 100 + roundedTwo;
    return negative ? -total : total;
  }

  /// Parses a user-entered litre string (e.g. "1.5" or "0.250") into integer millilitres.
  static int? parseLitresToMl(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(cleaned);
    if (match == null) return null;
    final whole = int.parse(match.group(1)!);
    final fracRaw = match.group(2) ?? '';
    final padded = fracRaw.padRight(4, '0');
    final threeDigits = int.parse(padded.substring(0, 3));
    final fourthDigit = int.parse(padded.substring(3, 4));
    final roundedThree = fourthDigit >= 5 ? threeDigits + 1 : threeDigits;
    return whole * 1000 + roundedThree;
  }

  static final NumberFormat _inrWholeFormatter = NumberFormat.decimalPattern('en_IN');

  /// Formats integer paise as Indian Rupees (e.g. `₹1,500` or `₹1,500.50`).
  static String formatPaise(int paise, {bool showZeroDecimals = false}) {
    final isNeg = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final remPaise = absPaise % 100;
    final rupeeStr = _inrWholeFormatter.format(rupees);
    final sign = isNeg ? '-' : '';
    if (remPaise == 0 && !showZeroDecimals) {
      return '$sign₹$rupeeStr';
    }
    final paiseStr = remPaise.toString().padLeft(2, '0');
    return '$sign₹$rupeeStr.$paiseStr';
  }

  /// Formats integer paise as plain decimal string (e.g. `"65.00"` or `"65.5"`).
  static String paiseToInputString(int paise) {
    final isNeg = paise < 0;
    final abs = paise.abs();
    final whole = abs ~/ 100;
    final rem = abs % 100;
    final prefix = isNeg ? '-' : '';
    if (rem == 0) return '$prefix$whole';
    return '$prefix$whole.${rem.toString().padLeft(2, '0')}';
  }

  /// Formats integer millilitres as litres (e.g. `"1.5 L"`, `"2.0 L"`, `"750 mL"` or `"1.25 L"`).
  static String formatMlAsLitres(int ml, {bool includeUnit = true}) {
    final whole = ml ~/ 1000;
    final rem = ml % 1000;
    String numPart;
    if (rem == 0) {
      numPart = '$whole';
    } else {
      final frac = rem.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
      numPart = '$whole.$frac';
    }
    return includeUnit ? '$numPart L' : numPart;
  }

  static String mlToInputString(int ml) => formatMlAsLitres(ml, includeUnit: false);

  /// Formats a DateTime or year/month into `YYYY-MM`.
  static String periodKey(int year, int month) =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  /// Formats a date as `YYYY-MM-DD`.
  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Parses `YYYY-MM-DD` to a local midnight DateTime.
  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// Parses `YYYY-MM` into `(year, month)`.
  static ({int year, int month}) parsePeriodKey(String key) {
    final parts = key.split('-');
    return (year: int.parse(parts[0]), month: int.parse(parts[1]));
  }

  static String formatMonthYear(int year, int month, {String locale = 'en'}) {
    final date = DateTime(year, month, 1);
    return DateFormat('MMMM yyyy', locale == 'mr' ? 'mr' : 'en_IN').format(date);
  }

  static String formatShortMonthYear(int year, int month, {String locale = 'en'}) {
    final date = DateTime(year, month, 1);
    return DateFormat('MMM yyyy', locale == 'mr' ? 'mr' : 'en_IN').format(date);
  }

  static String formatDateDisplay(DateTime d, {String locale = 'en'}) {
    return DateFormat('dd MMM yyyy', locale == 'mr' ? 'mr' : 'en_IN').format(d);
  }

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  /// Normalizes an Indian/international phone number to digits for `wa.me/<digits>`.
  /// Defaults 10-digit local numbers to country code `91` (India).
  static String? normalizeWhatsAppDigits(String? raw) {
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    if (digits.length == 10) return '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    if (digits.length >= 11 && digits.length <= 15) return digits;
    return null;
  }

  /// Escapes a value for RFC-4180 CSV output.
  static String csvCell(Object? value) {
    final str = value?.toString() ?? '';
    if (str.contains(',') || str.contains('"') || str.contains('\n') || str.contains('\r')) {
      return '"${str.replaceAll('"', '""')}"';
    }
    return str;
  }
}
