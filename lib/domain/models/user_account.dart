import 'package:equatable/equatable.dart';

class UserAccount extends Equatable {
  const UserAccount({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
    this.isDemo = false,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool emailVerified;
  final bool isDemo;

  UserAccount copyWith({
    String? uid,
    String? email,
    String? displayName,
    bool? emailVerified,
    bool? isDemo,
  }) {
    return UserAccount(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      emailVerified: emailVerified ?? this.emailVerified,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'emailVerified': emailVerified,
        'isDemo': isDemo,
      };

  factory UserAccount.fromJson(Map<String, dynamic> json) => UserAccount(
        uid: json['uid'] as String,
        email: json['email'] as String,
        displayName: (json['displayName'] as String?) ?? '',
        emailVerified: (json['emailVerified'] as bool?) ?? false,
        isDemo: (json['isDemo'] as bool?) ?? false,
      );

  @override
  List<Object?> get props => [uid, email, displayName, emailVerified, isDemo];
}
