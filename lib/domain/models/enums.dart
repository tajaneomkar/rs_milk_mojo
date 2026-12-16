/// A single delivery round.
enum Shift {
  morning,
  evening;

  static Shift parse(String? raw) => raw == 'evening' ? evening : morning;

  String get l10nKey => name; // 'morning' / 'evening'
}

/// Which round(s) a farmer works or a customer receives milk in.
enum ShiftChoice {
  morning,
  evening,
  both;

  static ShiftChoice parse(String? raw) {
    switch (raw) {
      case 'evening':
        return evening;
      case 'both':
        return both;
      default:
        return morning;
    }
  }

  bool includes(Shift s) =>
      this == both ||
      (this == morning && s == Shift.morning) ||
      (this == evening && s == Shift.evening);

  /// Shift to preselect on the milk entry screen.
  Shift defaultShift(DateTime now) {
    switch (this) {
      case morning:
        return Shift.morning;
      case evening:
        return Shift.evening;
      case both:
        return now.hour < 14 ? Shift.morning : Shift.evening;
    }
  }

  String get l10nKey => this == both ? 'both_shifts' : name;
}

enum PaymentMethod {
  cash,
  upi,
  bank,
  other;

  static PaymentMethod parse(String? raw) {
    switch (raw) {
      case 'upi':
        return upi;
      case 'bank':
      case 'bank_transfer':
        return bank;
      case 'other':
        return other;
      default:
        return cash;
    }
  }

  String get l10nKey => 'pay_$name';
}

enum ExpenseKind {
  dairy,
  household;

  static ExpenseKind parse(String? raw) =>
      raw == 'household' ? household : dairy;
}

/// Expense categories. [dairy]/[household] say where the category is offered,
/// [cow] marks the categories offered for an individual cow.
enum ExpenseCategory {
  cattleFeed(dairy: true, cow: true),
  fodder(dairy: true, cow: true),
  medicine(dairy: true, cow: true),
  doctor(dairy: true, cow: true),
  vaccination(dairy: true, cow: true),
  treatment(dairy: true, cow: true),
  electricity(dairy: true, household: true),
  water(dairy: true),
  labour(dairy: true),
  transport(dairy: true, household: true),
  equipment(dairy: true),
  maintenance(dairy: true),
  groceries(household: true),
  education(household: true),
  medical(household: true),
  shopping(household: true),
  other(dairy: true, cow: true, household: true);

  const ExpenseCategory({
    this.dairy = false,
    this.cow = false,
    this.household = false,
  });

  final bool dairy;
  final bool cow;
  final bool household;

  static ExpenseCategory parse(String? raw) {
    for (final c in values) {
      if (c.name == raw) return c;
    }
    // Legacy values from the earlier version of the app.
    switch (raw) {
      case 'feed':
        return cattleFeed;
      case 'veterinary':
        return doctor;
      default:
        return other;
    }
  }

  static List<ExpenseCategory> forKind(ExpenseKind kind) => values
      .where((c) => kind == ExpenseKind.household ? c.household : c.dairy)
      .toList();

  static List<ExpenseCategory> get forCow =>
      values.where((c) => c.cow).toList();

  String get l10nKey => 'cat_$name';
}
