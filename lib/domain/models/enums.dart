/// Core enumerations for Dairy Ledger domain entities.
enum FarmRole {
  owner('owner'),
  staff('staff');

  const FarmRole(this.value);
  final String value;

  static FarmRole fromString(String? raw) =>
      raw == 'staff' ? FarmRole.staff : FarmRole.owner;
}

enum MilkShift {
  morning('morning'),
  evening('evening');

  const MilkShift(this.value);
  final String value;

  static MilkShift fromString(String? raw) =>
      raw == 'evening' ? MilkShift.evening : MilkShift.morning;
}

enum DeliverySchedule {
  morning('morning'),
  evening('evening'),
  both('both');

  const DeliverySchedule(this.value);
  final String value;

  static DeliverySchedule fromString(String? raw) {
    switch (raw) {
      case 'morning':
        return DeliverySchedule.morning;
      case 'evening':
        return DeliverySchedule.evening;
      default:
        return DeliverySchedule.both;
    }
  }

  bool includesShift(MilkShift shift) {
    if (this == DeliverySchedule.both) return true;
    return (this == DeliverySchedule.morning && shift == MilkShift.morning) ||
        (this == DeliverySchedule.evening && shift == MilkShift.evening);
  }
}

enum DeliveryStatus {
  draft('draft'),
  delivered('delivered'),
  skipped('skipped'),
  paused('paused'),
  missed('missed');

  const DeliveryStatus(this.value);
  final String value;

  static DeliveryStatus fromString(String? raw) {
    switch (raw) {
      case 'delivered':
        return DeliveryStatus.delivered;
      case 'skipped':
        return DeliveryStatus.skipped;
      case 'paused':
        return DeliveryStatus.paused;
      case 'missed':
        return DeliveryStatus.missed;
      default:
        return DeliveryStatus.draft;
    }
  }

  bool get isBillable => this == DeliveryStatus.delivered;
  bool get isConfirmedFinal => this != DeliveryStatus.draft;
}

enum InvoiceStatus {
  draft('draft'),
  unpaid('unpaid'),
  partiallyPaid('partially_paid'),
  paid('paid'),
  overdue('overdue');

  const InvoiceStatus(this.value);
  final String value;

  static InvoiceStatus fromString(String? raw) {
    switch (raw) {
      case 'draft':
        return InvoiceStatus.draft;
      case 'partially_paid':
        return InvoiceStatus.partiallyPaid;
      case 'paid':
        return InvoiceStatus.paid;
      case 'overdue':
        return InvoiceStatus.overdue;
      default:
        return InvoiceStatus.unpaid;
    }
  }
}

enum PaymentMethod {
  cash('cash'),
  upi('upi'),
  bankTransfer('bank_transfer'),
  other('other');

  const PaymentMethod(this.value);
  final String value;

  static PaymentMethod fromString(String? raw) {
    switch (raw) {
      case 'upi':
        return PaymentMethod.upi;
      case 'bank_transfer':
        return PaymentMethod.bankTransfer;
      case 'other':
        return PaymentMethod.other;
      default:
        return PaymentMethod.cash;
    }
  }

  String get displayLabel {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.upi:
        return 'UPI';
      case PaymentMethod.bankTransfer:
        return 'Bank Transfer';
      case PaymentMethod.other:
        return 'Other';
    }
  }
}

enum CowStatus {
  lactating('lactating'),
  dry('dry'),
  pregnant('pregnant'),
  sick('sick'),
  retired('retired');

  const CowStatus(this.value);
  final String value;

  static CowStatus fromString(String? raw) {
    switch (raw) {
      case 'dry':
        return CowStatus.dry;
      case 'pregnant':
        return CowStatus.pregnant;
      case 'sick':
        return CowStatus.sick;
      case 'retired':
        return CowStatus.retired;
      default:
        return CowStatus.lactating;
    }
  }

  String get displayLabel {
    switch (this) {
      case CowStatus.lactating:
        return 'Lactating';
      case CowStatus.dry:
        return 'Dry';
      case CowStatus.pregnant:
        return 'Pregnant';
      case CowStatus.sick:
        return 'Under Care';
      case CowStatus.retired:
        return 'Retired';
    }
  }
}

enum HerdEventType {
  calving('calving'),
  breeding('breeding'),
  vaccination('vaccination'),
  healthCheck('health_check'),
  other('other');

  const HerdEventType(this.value);
  final String value;

  static HerdEventType fromString(String? raw) {
    switch (raw) {
      case 'calving':
        return HerdEventType.calving;
      case 'breeding':
        return HerdEventType.breeding;
      case 'vaccination':
        return HerdEventType.vaccination;
      case 'health_check':
        return HerdEventType.healthCheck;
      default:
        return HerdEventType.other;
    }
  }

  String get displayLabel {
    switch (this) {
      case HerdEventType.calving:
        return 'Calving';
      case HerdEventType.breeding:
        return 'Breeding / AI';
      case HerdEventType.vaccination:
        return 'Vaccination';
      case HerdEventType.healthCheck:
        return 'Health Check';
      case HerdEventType.other:
        return 'Other';
    }
  }
}

enum ExpenseCategory {
  feed('feed'),
  veterinary('veterinary'),
  labour('labour'),
  transport('transport'),
  equipment('equipment'),
  other('other');

  const ExpenseCategory(this.value);
  final String value;

  static ExpenseCategory fromString(String? raw) {
    switch (raw) {
      case 'veterinary':
        return ExpenseCategory.veterinary;
      case 'labour':
        return ExpenseCategory.labour;
      case 'transport':
        return ExpenseCategory.transport;
      case 'equipment':
        return ExpenseCategory.equipment;
      case 'other':
        return ExpenseCategory.other;
      default:
        return ExpenseCategory.feed;
    }
  }

  String get displayLabel {
    switch (this) {
      case ExpenseCategory.feed:
        return 'Feed & Fodder';
      case ExpenseCategory.veterinary:
        return 'Veterinary Care';
      case ExpenseCategory.labour:
        return 'Labour';
      case ExpenseCategory.transport:
        return 'Transport';
      case ExpenseCategory.equipment:
        return 'Equipment';
      case ExpenseCategory.other:
        return 'Other';
    }
  }
}

enum SyncRecordState {
  synced('synced'),
  pendingSync('pending_sync'),
  failed('failed');

  const SyncRecordState(this.value);
  final String value;

  static SyncRecordState fromString(String? raw) {
    switch (raw) {
      case 'pending_sync':
        return SyncRecordState.pendingSync;
      case 'failed':
        return SyncRecordState.failed;
      default:
        return SyncRecordState.synced;
    }
  }
}
