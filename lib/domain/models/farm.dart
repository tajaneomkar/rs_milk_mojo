import 'package:equatable/equatable.dart';

import 'enums.dart';

/// The farmer's profile. Each farmer account owns exactly one farm, and the
/// farm id is the farmer's user id, so farms can never be mixed up.
class Farm extends Equatable {
  const Farm({
    required this.id,
    required this.farmerName,
    required this.dairyName,
    required this.phone,
    required this.ratePaise,
    required this.shift,
    required this.language,
    required this.createdAt,
  });

  final String id;
  final String farmerName;
  final String dairyName;
  final String phone;

  /// Default milk rate per litre, in paise.
  final int ratePaise;
  final ShiftChoice shift;

  /// 'mr', 'hi' or 'en'.
  final String language;
  final DateTime createdAt;

  Farm copyWith({
    String? farmerName,
    String? dairyName,
    String? phone,
    int? ratePaise,
    ShiftChoice? shift,
    String? language,
  }) => Farm(
    id: id,
    farmerName: farmerName ?? this.farmerName,
    dairyName: dairyName ?? this.dairyName,
    phone: phone ?? this.phone,
    ratePaise: ratePaise ?? this.ratePaise,
    shift: shift ?? this.shift,
    language: language ?? this.language,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ownerUid': id,
    'farmerName': farmerName,
    'dairyName': dairyName,
    'phone': phone,
    'ratePaise': ratePaise,
    'shift': shift.name,
    'language': language,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Farm.fromJson(Map<String, dynamic> j) => Farm(
    id: j['id'] as String,
    farmerName: (j['farmerName'] as String?) ?? '',
    dairyName: (j['dairyName'] as String?) ?? '',
    phone: (j['phone'] as String?) ?? '',
    ratePaise: (j['ratePaise'] as num?)?.toInt() ?? 6000,
    shift: ShiftChoice.parse(j['shift'] as String?),
    language: _lang(j['language'] as String?),
    createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
  );

  static String _lang(String? raw) =>
      const ['mr', 'hi', 'en'].contains(raw) ? raw! : 'mr';

  @override
  List<Object?> get props => [
    id,
    farmerName,
    dairyName,
    phone,
    ratePaise,
    shift,
    language,
    createdAt,
  ];
}
