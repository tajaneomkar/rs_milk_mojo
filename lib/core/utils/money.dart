/// Precision-safe money and milk arithmetic.
///
/// Money is always stored as integer paise (₹1 = 100 paise) and milk as
/// integer millilitres (1 L = 1000 mL), so bills never suffer from
/// floating-point rounding errors.
class Money {
  Money._();

  /// Charge for [ml] millilitres at [ratePaise] per litre, rounded half-up to
  /// the nearest paisa.
  static int lineCharge(int ml, int ratePaise) {
    if (ml <= 0 || ratePaise <= 0) return 0;
    return (ml * ratePaise + 500) ~/ 1000;
  }

  /// Parses "65", "65.5", "₹1,250.75" into paise. Returns null if invalid.
  static int? parseRupees(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(',', '')
        .replaceAll('₹', '')
        .replaceAll(' ', '');
    if (cleaned.isEmpty) return null;
    final m = RegExp(r'^(\d{1,9})(?:\.(\d{0,2}))?$').firstMatch(cleaned);
    if (m == null) return null;
    final whole = int.parse(m.group(1)!);
    final frac = (m.group(2) ?? '').padRight(2, '0');
    return whole * 100 + int.parse(frac);
  }

  /// Parses litres ("1", "1.5", "0.25") into millilitres.
  static int? parseLitres(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.').replaceAll(' ', '');
    if (cleaned.isEmpty) return null;
    final m = RegExp(r'^(\d{1,3})(?:\.(\d{0,3}))?$').firstMatch(cleaned);
    if (m == null) return null;
    final whole = int.parse(m.group(1)!);
    final frac = (m.group(2) ?? '').padRight(3, '0');
    return whole * 1000 + int.parse(frac);
  }

  static String _groupIndian(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }

  /// ₹1,500 or ₹1,500.50 (Indian digit grouping).
  static String format(int paise, {bool symbol = true}) {
    final neg = paise < 0;
    final abs = paise.abs();
    final rupees = _groupIndian(abs ~/ 100);
    final rem = abs % 100;
    final body = rem == 0
        ? rupees
        : '$rupees.${rem.toString().padLeft(2, '0')}';
    return '${neg ? '-' : ''}${symbol ? '₹' : ''}$body';
  }

  /// Plain value for text fields: "65" or "65.50".
  static String toInput(int paise) {
    final whole = paise ~/ 100;
    final rem = paise % 100;
    return rem == 0 ? '$whole' : '$whole.${rem.toString().padLeft(2, '0')}';
  }

  /// "1 L", "1.5 L", "0.25 L".
  static String litres(int ml, {bool unit = true}) {
    final whole = ml ~/ 1000;
    final rem = ml % 1000;
    var s = '$whole';
    if (rem != 0) {
      s = '$whole.${rem.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '')}';
    }
    return unit ? '$s L' : s;
  }

  static String litresInput(int ml) => litres(ml, unit: false);
}

/// Indian mobile number helpers for WhatsApp.
class Phone {
  Phone._();

  /// Returns the number as 91XXXXXXXXXX, or null when it is not a valid
  /// Indian mobile number.
  static String? normalizeIndian(String? raw) {
    if (raw == null) return null;
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0091')) digits = digits.substring(2);
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    if (digits.length != 10) return null;
    if (!RegExp(r'^[6-9]').hasMatch(digits)) return null;
    return '91$digits';
  }

  static bool isValidIndian(String? raw) => normalizeIndian(raw) != null;

  /// Keeps the 10 digit local part for display/storage.
  static String tenDigits(String raw) {
    final n = normalizeIndian(raw);
    return n == null ? raw.trim() : n.substring(2);
  }
}
