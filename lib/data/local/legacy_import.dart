import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/dates.dart';
import '../../domain/billing/billing.dart';
import '../../domain/models/cow.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/farm.dart';
import '../../domain/models/milk_day.dart';
import '../../domain/models/payment.dart';
import '../../domain/repositories/farm_data_source.dart';

/// One-time import of data saved on this device by the previous version of
/// the app ("Dairy Ledger" local store). Nothing is deleted from the old
/// store, so the import can be repeated safely if needed.
class LegacyImport {
  LegacyImport._();

  static const _legacyKey = 'dl_local_store_v1';

  static Future<bool> run(
    SharedPreferences prefs,
    String uid,
    FarmDataSource target,
  ) async {
    final doneKey = 'rsm2.$uid.legacyImported';
    if (prefs.getBool(doneKey) == true) return false;
    final raw = prefs.getString(_legacyKey);
    if (raw == null || raw.isEmpty) return false;
    try {
      final store = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final farms = Map<String, dynamic>.from((store['farms'] as Map?) ?? {});
      Map<String, dynamic>? oldFarm;
      for (final f in farms.values) {
        final m = Map<String, dynamic>.from(f as Map);
        if (m['ownerUid'] == uid && m['isDemo'] != true) {
          oldFarm = m;
          break;
        }
      }
      if (oldFarm == null) return false;
      final farmId = oldFarm['id'] as String;
      List<Map<String, dynamic>> listOf(String name) {
        final byFarm = (store[name] as Map?) ?? const {};
        final list = (byFarm[farmId] as List?) ?? const [];
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }

      // Milk: only delivered entries with a quantity are billable.
      final days = <String, Map<String, MilkEntry>>{};
      final firstDate = <String, String>{};
      for (final d in listOf('deliveries')) {
        if (d['status'] != 'delivered') continue;
        final ml = (d['quantityMl'] as num?)?.toInt() ?? 0;
        if (ml <= 0) continue;
        final cid = d['customerId'] as String;
        final dateKey = d['dateKey'] as String;
        final id = MilkDay.makeId(dateKey, Shift.parse(d['shift'] as String?));
        days.putIfAbsent(id, () => {})[cid] = MilkEntry(
          ml: ml,
          ratePaise: (d['ratePerLitrePaise'] as num?)?.toInt() ?? 0,
        );
        if (dateKey.compareTo(firstDate[cid] ?? '9999') < 0) {
          firstDate[cid] = dateKey;
        }
      }

      final payments = <Payment>[];
      for (final p in listOf('payments')) {
        if (p['reversed'] == true) continue;
        final date = DateTime.parse(p['paymentDate'] as String);
        final dateKey = Dates.key(date);
        final cid = p['customerId'] as String;
        payments.add(
          Payment(
            id: p['id'] as String,
            customerId: cid,
            amountPaise: (p['amountPaise'] as num).toInt(),
            dateKey: dateKey,
            billMonth: Month.of(date).key,
            method: PaymentMethod.parse(p['method'] as String?),
            note: (p['notes'] as String?) ?? '',
            createdAt: DateTime.tryParse('${p['createdAt']}') ?? date,
          ),
        );
        if (dateKey.compareTo(firstDate[cid] ?? '9999') < 0) {
          firstDate[cid] = dateKey;
        }
      }

      final opening = <String, int>{};
      for (final a in listOf('adjustments')) {
        if (a['reversed'] == true || a['kind'] != 'opening_balance') continue;
        final cid = a['customerId'] as String;
        opening[cid] = (opening[cid] ?? 0) + (a['amountPaise'] as num).toInt();
      }

      final customers = <String, Customer>{};
      for (final c in listOf('customers')) {
        final id = c['id'] as String;
        final created =
            DateTime.tryParse('${c['createdAt']}') ?? DateTime.now();
        var start = Dates.key(created);
        final first = firstDate[id];
        if (first != null && first.compareTo(start) < 0) start = first;
        final morning = (c['defaultMorningMl'] as num?)?.toInt() ?? 0;
        final evening = (c['defaultEveningMl'] as num?)?.toInt() ?? 0;
        final qty = morning > 0 ? morning : (evening > 0 ? evening : 1000);
        final phone =
            ((c['whatsappNumber'] as String?)?.trim().isNotEmpty ?? false)
            ? c['whatsappNumber'] as String
            : (c['phone'] as String?) ?? '';
        final address = [
          c['address'],
          c['notes'],
        ].whereType<String>().where((s) => s.trim().isNotEmpty).join(', ');
        customers[id] = Customer(
          id: id,
          name: (c['name'] as String?) ?? '',
          phone: phone,
          quantityMl: qty,
          ratePaise: (c['pricePerLitrePaise'] as num?)?.toInt() ?? 6000,
          shift: ShiftChoice.parse(c['schedule'] as String?),
          startDate: Dates.parse(start),
          address: address,
          openingBalancePaise: (opening[id] ?? 0) > 0 ? opening[id]! : 0,
          active: c['archived'] != true,
          createdAt: created,
        );
      }

      // Write everything.
      final shift = oldFarm['defaultShift'] == 'evening'
          ? ShiftChoice.evening
          : ShiftChoice.morning;
      await target.saveFarm(
        Farm(
          id: uid,
          farmerName: (oldFarm['ownerName'] as String?) ?? '',
          dairyName: (oldFarm['name'] as String?) ?? '',
          phone: (oldFarm['phoneNumber'] as String?) ?? '',
          ratePaise:
              (oldFarm['defaultPricePerLitrePaise'] as num?)?.toInt() ?? 6000,
          shift: shift,
          language: const ['mr', 'hi', 'en'].contains(oldFarm['languageCode'])
              ? oldFarm['languageCode'] as String
              : 'mr',
          createdAt:
              DateTime.tryParse('${oldFarm['createdAt']}') ?? DateTime.now(),
        ),
      );
      for (final c in customers.values) {
        await target.saveCustomer(c);
      }

      final milkDays = days.entries.map((e) {
        final parts = e.key.split('_');
        return MilkDay(
          dateKey: parts[0],
          shift: Shift.parse(parts[1]),
          entries: Map.of(e.value)
            ..removeWhere((cid, _) => !customers.containsKey(cid)),
        );
      }).toList();
      final byMonth = <String, List<MilkDay>>{};
      for (final d in milkDays) {
        byMonth.putIfAbsent(d.month.key, () => []).add(d);
      }
      for (final entry in byMonth.entries) {
        final totals = Billing.milkTotals(entry.value, customers);
        for (final d in entry.value) {
          await target.saveMilkDay(d, totals);
        }
      }

      final paymentsByMonth = <String, List<Payment>>{};
      for (final p in payments) {
        if (!customers.containsKey(p.customerId)) continue;
        paymentsByMonth.putIfAbsent(p.billMonth, () => []).add(p);
      }
      for (final entry in paymentsByMonth.entries) {
        final paid = Billing.paidTotals(entry.value);
        for (final p in entry.value) {
          await target.savePayment(p, paid);
        }
      }

      for (final c in listOf('cows')) {
        final tag = (c['earTag'] as String?) ?? '';
        final name = (c['name'] as String?) ?? '';
        await target.saveCow(
          Cow(
            id: c['id'] as String,
            name: name.isEmpty ? tag : (tag.isEmpty ? name : '$name ($tag)'),
            breed: (c['breed'] as String?) ?? '',
            notes: (c['notes'] as String?) ?? '',
            active: c['status'] != 'retired',
            createdAt: DateTime.tryParse('${c['createdAt']}') ?? DateTime.now(),
          ),
        );
      }

      for (final e in listOf('expenses')) {
        final household = e['category'] == 'household';
        await target.saveExpense(
          Expense(
            id: e['id'] as String,
            kind: household ? ExpenseKind.household : ExpenseKind.dairy,
            category: household
                ? ExpenseCategory.other
                : ExpenseCategory.parse(e['category'] as String?),
            amountPaise: (e['amountPaise'] as num).toInt(),
            dateKey: Dates.key(DateTime.parse(e['expenseDate'] as String)),
            cowId: household ? null : e['cowId'] as String?,
            note: (e['notes'] as String?) ?? '',
            createdAt: DateTime.tryParse('${e['createdAt']}') ?? DateTime.now(),
          ),
        );
      }

      await prefs.setBool(doneKey, true);
      return true;
    } catch (e, s) {
      debugPrint('Legacy import skipped: $e\n$s');
      return false;
    }
  }
}
