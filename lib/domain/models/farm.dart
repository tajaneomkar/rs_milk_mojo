import 'package:equatable/equatable.dart';
import 'enums.dart';

class Farm extends Equatable {
  const Farm({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.ownerName,
    required this.phoneNumber,
    this.address = '',
    this.logoUrl,
    required this.defaultPricePerLitrePaise,
    this.preferredDueDay = 5,
    this.languageCode = 'en',
    this.timeZone = 'Asia/Kolkata',
    this.isDemo = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String ownerUid;
  final String ownerName;
  final String phoneNumber;
  final String address;
  final String? logoUrl;
  final int defaultPricePerLitrePaise;
  final int preferredDueDay;
  final String languageCode;
  final String timeZone;
  final bool isDemo;
  final DateTime createdAt;

  Farm copyWith({
    String? id,
    String? name,
    String? ownerUid,
    String? ownerName,
    String? phoneNumber,
    String? address,
    String? logoUrl,
    int? defaultPricePerLitrePaise,
    int? preferredDueDay,
    String? languageCode,
    String? timeZone,
    bool? isDemo,
    DateTime? createdAt,
  }) {
    return Farm(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerUid: ownerUid ?? this.ownerUid,
      ownerName: ownerName ?? this.ownerName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      address: address ?? this.address,
      logoUrl: logoUrl ?? this.logoUrl,
      defaultPricePerLitrePaise:
          defaultPricePerLitrePaise ?? this.defaultPricePerLitrePaise,
      preferredDueDay: preferredDueDay ?? this.preferredDueDay,
      languageCode: languageCode ?? this.languageCode,
      timeZone: timeZone ?? this.timeZone,
      isDemo: isDemo ?? this.isDemo,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ownerUid': ownerUid,
        'ownerName': ownerName,
        'phoneNumber': phoneNumber,
        'address': address,
        'logoUrl': logoUrl,
        'defaultPricePerLitrePaise': defaultPricePerLitrePaise,
        'preferredDueDay': preferredDueDay,
        'languageCode': languageCode,
        'timeZone': timeZone,
        'isDemo': isDemo,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Farm.fromJson(Map<String, dynamic> json) => Farm(
        id: json['id'] as String,
        name: json['name'] as String,
        ownerUid: json['ownerUid'] as String,
        ownerName: (json['ownerName'] as String?) ?? '',
        phoneNumber: (json['phoneNumber'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        logoUrl: json['logoUrl'] as String?,
        defaultPricePerLitrePaise:
            (json['defaultPricePerLitrePaise'] as num?)?.toInt() ?? 6500,
        preferredDueDay: (json['preferredDueDay'] as num?)?.toInt() ?? 5,
        languageCode: (json['languageCode'] as String?) ?? 'en',
        timeZone: (json['timeZone'] as String?) ?? 'Asia/Kolkata',
        isDemo: (json['isDemo'] as bool?) ?? false,
        createdAt: json['createdAt'] is String
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
      );

  @override
  List<Object?> get props => [
        id,
        name,
        ownerUid,
        ownerName,
        phoneNumber,
        address,
        logoUrl,
        defaultPricePerLitrePaise,
        preferredDueDay,
        languageCode,
        timeZone,
        isDemo,
        createdAt,
      ];
}

class FarmMember extends Equatable {
  const FarmMember({
    required this.uid,
    required this.farmId,
    required this.email,
    required this.displayName,
    required this.role,
    this.active = true,
    required this.joinedAt,
  });

  final String uid;
  final String farmId;
  final String email;
  final String displayName;
  final FarmRole role;
  final bool active;
  final DateTime joinedAt;

  bool get isOwner => role == FarmRole.owner && active;

  FarmMember copyWith({
    FarmRole? role,
    bool? active,
    String? displayName,
  }) =>
      FarmMember(
        uid: uid,
        farmId: farmId,
        email: email,
        displayName: displayName ?? this.displayName,
        role: role ?? this.role,
        active: active ?? this.active,
        joinedAt: joinedAt,
      );

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'farmId': farmId,
        'email': email,
        'displayName': displayName,
        'role': role.value,
        'active': active,
        'joinedAt': joinedAt.toIso8601String(),
      };

  factory FarmMember.fromJson(Map<String, dynamic> json) => FarmMember(
        uid: json['uid'] as String,
        farmId: json['farmId'] as String,
        email: (json['email'] as String?) ?? '',
        displayName: (json['displayName'] as String?) ?? '',
        role: FarmRole.fromString(json['role'] as String?),
        active: (json['active'] as bool?) ?? true,
        joinedAt: json['joinedAt'] is String
            ? DateTime.parse(json['joinedAt'] as String)
            : DateTime.now(),
      );

  @override
  List<Object?> get props => [uid, farmId, email, displayName, role, active, joinedAt];
}

class StaffInvite extends Equatable {
  const StaffInvite({
    required this.id,
    required this.farmId,
    required this.email,
    required this.role,
    required this.invitedByUid,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String email;
  final FarmRole role;
  final String invitedByUid;
  final String status; // pending, accepted, revoked
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'email': email,
        'role': role.value,
        'invitedByUid': invitedByUid,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
      };

  factory StaffInvite.fromJson(Map<String, dynamic> json) => StaffInvite(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        email: json['email'] as String,
        role: FarmRole.fromString(json['role'] as String?),
        invitedByUid: (json['invitedByUid'] as String?) ?? '',
        status: (json['status'] as String?) ?? 'pending',
        createdAt: json['createdAt'] is String
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
      );

  @override
  List<Object?> get props => [id, farmId, email, role, invitedByUid, status, createdAt];
}
