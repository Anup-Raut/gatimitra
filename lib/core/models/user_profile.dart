/// Connectivity status returned by `GET /health`.
class BackendHealth {
  const BackendHealth({
    required this.isConnected,
    this.service,
    this.db,
    this.errorMessage,
  });

  final bool isConnected;
  final String? service;
  final String? db;
  final String? errorMessage;
}

/// Active GatiMitra user profile persisted locally and in SQLite.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.age,
    required this.heightCm,
    required this.preferredLang,
    required this.role,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final int age;
  final double heightCm;
  final String preferredLang;
  final String role; // 'senior' | 'caregiver'
  final String createdAt;

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Friend';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  UserProfile copyWith({
    String? id,
    String? fullName,
    int? age,
    double? heightCm,
    String? preferredLang,
    String? role,
    String? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      age: age ?? this.age,
      heightCm: heightCm ?? this.heightCm,
      preferredLang: preferredLang ?? this.preferredLang,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'age': age,
      'height_cm': heightCm,
      'preferred_lang': preferredLang,
      'role': role,
      'created_at': createdAt,
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as String?) ?? '',
      fullName: (json['full_name'] as String?) ?? '',
      age: (json['age'] as num?)?.toInt() ?? 0,
      heightCm: (json['height_cm'] as num?)?.toDouble() ?? 160.0,
      preferredLang: (json['preferred_lang'] as String?) ?? 'en',
      role: (json['role'] as String?) ?? 'senior',
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }
}

/// DPDP opt-in consent log entry.
class ConsentLog {
  const ConsentLog({
    required this.id,
    required this.userId,
    required this.consentVersion,
    required this.accepted,
    required this.acceptedAt,
  });

  final String id;
  final String userId;
  final String consentVersion;
  final bool accepted;
  final String acceptedAt;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'consent_version': consentVersion,
      'accepted': accepted,
      'accepted_at': acceptedAt,
    };
  }

  factory ConsentLog.fromJson(Map<String, dynamic> json) {
    return ConsentLog(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      consentVersion: (json['consent_version'] as String?) ?? 'dpdp-v1',
      accepted: json['accepted'] == true || json['accepted'] == 1,
      acceptedAt: (json['accepted_at'] as String?) ?? '',
    );
  }
}
