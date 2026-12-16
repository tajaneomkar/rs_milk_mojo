import '../../core/errors/app_exception.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../models/cow.dart';
import '../models/customer.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/farm.dart';
import '../models/milk_day.dart';
import '../models/payment.dart';

/// Business rules checked before anything is written, by every repository
/// (local and Firebase). Throws [AppException] with a translation key.
class DomainRules {
  DomainRules._();

  static const int maxMlPerEntry = 50000; // 50 L
  static const int maxRatePaise = 100000; // ₹1000 per litre
  static const int maxAmountPaise = 100000000; // ₹10,00,000

  static void farm(Farm f) {
    if (f.farmerName.trim().isEmpty) {
      throw const AppException('err_name_required');
    }
    if (f.dairyName.trim().isEmpty) {
      throw const AppException('err_dairy_required');
    }
    if (f.phone.trim().isNotEmpty && !Phone.isValidIndian(f.phone)) {
      throw const AppException('err_phone_invalid');
    }
    if (f.ratePaise <= 0 || f.ratePaise > maxRatePaise) {
      throw const AppException('err_rate_invalid');
    }
  }

  static void customer(Customer c) {
    if (c.name.trim().isEmpty) throw const AppException('err_name_required');
    if (c.quantityMl <= 0 || c.quantityMl > maxMlPerEntry) {
      throw const AppException('err_qty_invalid');
    }
    if (c.ratePaise <= 0 || c.ratePaise > maxRatePaise) {
      throw const AppException('err_rate_invalid');
    }
    if (Dates.isFuture(c.startDate)) {
      throw const AppException('err_start_future');
    }
    if (c.phone.trim().isNotEmpty && !Phone.isValidIndian(c.phone)) {
      throw const AppException('err_phone_invalid');
    }
    if (c.openingBalancePaise < 0 || c.openingBalancePaise > maxAmountPaise) {
      throw const AppException('err_amount_invalid');
    }
  }

  static void milkDay(MilkDay day, Map<String, Customer> customers) {
    final date = Dates.parse(day.dateKey);
    if (Dates.isFuture(date)) throw const AppException('err_date_future');
    day.entries.forEach((cid, e) {
      final c = customers[cid];
      if (c == null) {
        throw AppException('err_generic', detail: 'unknown customer $cid');
      }
      if (!c.startedBy(day.dateKey)) {
        throw const AppException('err_before_start');
      }
      if (e.ml < 0 || e.ml > maxMlPerEntry) {
        throw const AppException('err_qty_invalid');
      }
      if (e.ratePaise < 0 || e.ratePaise > maxRatePaise) {
        throw const AppException('err_rate_invalid');
      }
    });
  }

  static void payment(Payment p, Customer c) {
    if (p.amountPaise <= 0 || p.amountPaise > maxAmountPaise) {
      throw const AppException('err_amount_invalid');
    }
    if (Dates.isFuture(p.date)) throw const AppException('err_date_future');
    final billMonth = Month.parse(p.billMonth);
    if (billMonth.isBefore(c.startMonth)) {
      throw const AppException('err_before_start');
    }
    if (billMonth.isAfter(Month.current())) {
      throw const AppException('err_date_future');
    }
  }

  static void expense(Expense e) {
    if (e.amountPaise <= 0 || e.amountPaise > maxAmountPaise) {
      throw const AppException('err_amount_invalid');
    }
    if (Dates.isFuture(e.date)) throw const AppException('err_date_future');
    if (e.kind == ExpenseKind.household && e.cowId != null) {
      throw const AppException(
        'err_generic',
        detail: 'household expense with cow',
      );
    }
  }

  static void cow(Cow c) {
    if (c.name.trim().isEmpty) throw const AppException('err_name_required');
    if (c.purchaseDate != null && Dates.isFuture(c.purchaseDate!)) {
      throw const AppException('err_date_future');
    }
    final p = c.purchasePaise;
    if (p != null && (p < 0 || p > maxAmountPaise)) {
      throw const AppException('err_amount_invalid');
    }
  }
}
