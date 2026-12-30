import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../l10n/app_strings.dart';
import '../models/user_profile.dart';

const String kConsentVersion = 'dpdp-v1';

// SharedPreferences keys
const String _kUserIdKey = 'gm_user_id';
const String _kProfileJsonKey = 'gm_profile_json';
const String _kConsentAcceptedKey = 'gm_consent_accepted';
const String _kConsentVersionKey = 'gm_consent_version';
const String _kConsentAcceptedAtKey = 'gm_consent_accepted_at';
const String _kCachedSessionsKey = 'gm_cached_sessions';
const String _kPendingSessionsKey = 'gm_pending_sessions';

String generateClientId({String prefix = 'gm'}) {
  final rand = Random.secure();
  final ts = DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36);
  final suffix = List.generate(
    10,
    (_) => rand.nextInt(36).toRadixString(36),
  ).join();
  return '$prefix-$ts-$suffix';
}

/// HTTP client wrapper for GatiMitra's custom FastAPI + SQLite backend.
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 6);

  Future<BackendHealth> checkHealth() async {
    try {
      final response = await _client.get(ApiConfig.healthUri).timeout(_timeout);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['status'] == 'ok') {
          return BackendHealth(
            isConnected: true,
            service: data['service'] as String?,
            db: data['db'] as String?,
          );
        }
        return const BackendHealth(
          isConnected: false,
          errorMessage: 'Unexpected health response',
        );
      }
      return BackendHealth(
        isConnected: false,
        errorMessage: 'HTTP ${response.statusCode}',
      );
    } catch (_) {
      return const BackendHealth(
        isConnected: false,
        errorMessage: 'Could not reach backend',
      );
    }
  }

  Future<UserProfile> upsertProfile(UserProfile profile) async {
    final response = await _client
        .post(
          ApiConfig.profilesUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(profile.toJson()),
        )
        .timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to save profile (HTTP ${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return UserProfile.fromJson(data);
  }

  Future<UserProfile?> getProfile(String userId) async {
    final response =
        await _client.get(ApiConfig.profileUri(userId)).timeout(_timeout);

    if (response.statusCode == 404) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to load profile (HTTP ${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return UserProfile.fromJson(data);
  }

  Future<ConsentLog> saveConsent({
    required String userId,
    String consentVersion = kConsentVersion,
    required bool accepted,
    String? acceptedAt,
  }) async {
    final payload = {
      'user_id': userId,
      'consent_version': consentVersion,
      'accepted': accepted,
      'accepted_at': acceptedAt ?? DateTime.now().toUtc().toIso8601String(),
    };

    final response = await _client
        .post(
          ApiConfig.consentUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to save consent (HTTP ${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ConsentLog.fromJson(data);
  }

  Future<void> deleteUser(String userId) async {
    final response =
        await _client.delete(ApiConfig.deleteUserUri(userId)).timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to delete user data (HTTP ${response.statusCode})');
    }
  }

  /// Persists numeric-only wellness assessment metrics to `POST /api/sessions`.
  Future<Map<String, dynamic>> saveAssessmentSession(
    Map<String, dynamic> payload,
  ) async {
    final response = await _client
        .post(
          ApiConfig.sessionsUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to save session (HTTP ${response.statusCode})');
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Lists saved numeric assessment sessions for [userId], newest first.
  Future<List<Map<String, dynamic>>> listAssessmentSessions(
    String userId,
  ) async {
    final response = await _client
        .get(ApiConfig.sessionsForUserUri(userId))
        .timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Failed to load sessions (HTTP ${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  /// Generates a read-only clinician share token via `POST /api/share/{user_id}`.
  Future<Map<String, dynamic>> createShareToken(String userId) async {
    final response =
        await _client.post(ApiConfig.shareUri(userId)).timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Failed to create share link (HTTP ${response.statusCode})',
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Loads a read-only clinician snapshot via `GET /api/share/{token}`.
  Future<Map<String, dynamic>> getShareSnapshot(String token) async {
    final response =
        await _client.get(ApiConfig.shareUri(token)).timeout(_timeout);

    if (response.statusCode == 410) {
      throw const ApiException('This share link has expired.');
    }
    if (response.statusCode == 404) {
      throw const ApiException('Share link not found.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Failed to load shared report (HTTP ${response.statusCode})',
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Seeds a 30-day hackathon demo profile (`stable` or `drift`).
  Future<UserProfile> seedDemoPreset(String preset) async {
    final response =
        await _client.post(ApiConfig.demoSeedUri(preset)).timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Failed to seed demo profile (HTTP ${response.statusCode})',
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return UserProfile.fromJson(data);
  }

  /// Requests a zero-PII multilingual caregiver summary (EN/HI/MR).
  Future<({List<String> bullets, String source})> fetchCaregiverSummary({
    required int wellnessScore,
    required String tier,
    required List<String> topFactors,
    required Map<String, dynamic> latestMetrics,
    required Map<String, dynamic> baselineMetrics,
    required String lang,
  }) async {
    final payload = {
      'wellness_score': wellnessScore,
      'tier': tier,
      'top_factors': topFactors,
      'latest_metrics': latestMetrics,
      'baseline_metrics': baselineMetrics,
      'lang': lang,
    };

    final response = await _client
        .post(
          ApiConfig.insightsSummaryUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Failed to fetch summary (HTTP ${response.statusCode})',
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final rawBullets = (data['bullets'] as List?) ?? const [];
    return (
      bullets: rawBullets.map((e) => e.toString()).toList(growable: false),
      source: (data['source'] as String?) ?? 'on-device-rules',
    );
  }

  /// Returns the most recent `camera_walk` gait speed (`gait_speed_mps`) > 0
  /// for [userId], or `null` if unavailable.
  Future<double?> getLatestWalkBaseline(String userId) async {
    try {
      final sessions = await listAssessmentSessions(userId);
      for (final s in sessions) {
        if (s['mode'] == 'camera_walk') {
          final speed = (s['gait_speed_mps'] as num?)?.toDouble();
          if (speed != null && speed > 0) {
            return speed;
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Local session storage backed by `shared_preferences`.
class SessionStorage {
  const SessionStorage(this._prefs);

  final SharedPreferences _prefs;

  String? get userId => _prefs.getString(_kUserIdKey);

  bool get consentAccepted => _prefs.getBool(_kConsentAcceptedKey) ?? false;

  String? get consentVersion => _prefs.getString(_kConsentVersionKey);

  String? get consentAcceptedAt => _prefs.getString(_kConsentAcceptedAtKey);

  UserProfile? loadProfile() {
    final raw = _prefs.getString(_kProfileJsonKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserProfile.fromJson(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveUserId(String userId) async {
    await _prefs.setString(_kUserIdKey, userId);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _prefs.setString(_kUserIdKey, profile.id);
    await _prefs.setString(_kProfileJsonKey, jsonEncode(profile.toJson()));
  }

  Future<void> saveConsent({
    required String userId,
    required String consentVersion,
    required bool accepted,
    required String acceptedAt,
  }) async {
    await _prefs.setString(_kUserIdKey, userId);
    await _prefs.setBool(_kConsentAcceptedKey, accepted);
    await _prefs.setString(_kConsentVersionKey, consentVersion);
    await _prefs.setString(_kConsentAcceptedAtKey, acceptedAt);
  }

  Future<void> saveCachedSessions(List<Map<String, dynamic>> sessions) async {
    await _prefs.setString(_kCachedSessionsKey, jsonEncode(sessions));
  }

  List<Map<String, dynamic>> loadCachedSessions() {
    final raw = _prefs.getString(_kCachedSessionsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  Future<void> enqueuePendingSession(Map<String, dynamic> payload) async {
    final pending = loadPendingSessions();
    final updated = [...pending, payload];
    await _prefs.setString(_kPendingSessionsKey, jsonEncode(updated));
  }

  List<Map<String, dynamic>> loadPendingSessions() {
    final raw = _prefs.getString(_kPendingSessionsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  Future<void> clearPendingSessions() async {
    await _prefs.remove(_kPendingSessionsKey);
  }

  Future<void> clearAll() async {
    await _prefs.remove(_kUserIdKey);
    await _prefs.remove(_kProfileJsonKey);
    await _prefs.remove(_kConsentAcceptedKey);
    await _prefs.remove(_kConsentVersionKey);
    await _prefs.remove(_kConsentAcceptedAtKey);
    await _prefs.remove(_kCachedSessionsKey);
    await _prefs.remove(_kPendingSessionsKey);
    await _prefs.remove(kPreferredLangKey);
  }
}

/// Active onboarding & profile state used by router guards and screens.
class ActiveSessionState {
  const ActiveSessionState({
    this.pendingUserId,
    this.profile,
    this.consentAccepted = false,
  });

  final String? pendingUserId;
  final UserProfile? profile;
  final bool consentAccepted;

  bool get isOnboarded => profile != null && consentAccepted;

  String? get effectiveUserId => profile?.id ?? pendingUserId;
}

class ActiveSessionNotifier extends Notifier<ActiveSessionState> {
  @override
  ActiveSessionState build() {
    final storage = ref.watch(sessionStorageProvider);
    final profile = storage.loadProfile();
    return ActiveSessionState(
      pendingUserId: storage.userId,
      profile: profile,
      consentAccepted: storage.consentAccepted,
    );
  }

  /// Records explicit DPDP opt-in consent locally and on the FastAPI backend.
  /// Returns `true` if synced to backend, `false` if saved locally while offline.
  Future<bool> recordConsent({bool allowOfflineFallback = true}) async {
    final storage = ref.read(sessionStorageProvider);
    final api = ref.read(apiServiceProvider);
    final userId = state.effectiveUserId ?? generateClientId();
    final acceptedAt = DateTime.now().toUtc().toIso8601String();

    await storage.saveConsent(
      userId: userId,
      consentVersion: kConsentVersion,
      accepted: true,
      acceptedAt: acceptedAt,
    );

    bool synced = false;
    try {
      await api.saveConsent(
        userId: userId,
        consentVersion: kConsentVersion,
        accepted: true,
        acceptedAt: acceptedAt,
      );
      synced = true;
    } catch (_) {
      if (!allowOfflineFallback) rethrow;
    }

    state = ActiveSessionState(
      pendingUserId: userId,
      profile: state.profile,
      consentAccepted: true,
    );
    return synced;
  }

  /// Saves the user profile to the backend (with optional local fallback) and
  /// persists it in `shared_preferences`.
  Future<bool> saveProfile({
    required String fullName,
    required int age,
    required double heightCm,
    required String role,
    bool allowOfflineFallback = true,
  }) async {
    final storage = ref.read(sessionStorageProvider);
    final api = ref.read(apiServiceProvider);
    final lang = ref.read(localeProvider).code;
    final userId = state.effectiveUserId ?? generateClientId();

    final draft = UserProfile(
      id: userId,
      fullName: fullName.trim(),
      age: age,
      heightCm: heightCm,
      preferredLang: lang,
      role: role,
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );

    UserProfile saved = draft;
    bool synced = false;
    try {
      saved = await api.upsertProfile(draft);
      synced = true;
    } catch (_) {
      if (!allowOfflineFallback) rethrow;
    }

    await storage.saveProfile(saved);
    state = ActiveSessionState(
      pendingUserId: saved.id,
      profile: saved,
      consentAccepted: state.consentAccepted,
    );
    return synced;
  }

  /// 1-Tap Demo Guest for hackathon judges:
  /// Creates "Asha Kulkarni, 68, 158 cm", logs DPDP consent, and enters `/home`.
  /// Gracefully falls back to local-only mode if the backend is offline.
  Future<bool> createDemoGuest() async {
    final storage = ref.read(sessionStorageProvider);
    final api = ref.read(apiServiceProvider);
    final lang = ref.read(localeProvider).code;
    final userId = 'demo-${generateClientId(prefix: 'asha')}';
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final guestProfile = UserProfile(
      id: userId,
      fullName: 'Asha Kulkarni',
      age: 68,
      heightCm: 158.0,
      preferredLang: lang,
      role: 'senior',
      createdAt: nowIso,
    );

    bool synced = false;
    UserProfile savedProfile = guestProfile;

    try {
      savedProfile = await api.upsertProfile(guestProfile);
      await api.saveConsent(
        userId: savedProfile.id,
        consentVersion: kConsentVersion,
        accepted: true,
        acceptedAt: nowIso,
      );
      synced = true;
    } catch (_) {
      // Allow demo judges to explore /home even if backend is offline.
      synced = false;
    }

    await storage.saveConsent(
      userId: savedProfile.id,
      consentVersion: kConsentVersion,
      accepted: true,
      acceptedAt: nowIso,
    );
    await storage.saveProfile(savedProfile);

    state = ActiveSessionState(
      pendingUserId: savedProfile.id,
      profile: savedProfile,
      consentAccepted: true,
    );
    return synced;
  }

  /// Switches active profile immediately (e.g. after seeding a 30-day demo).
  Future<void> switchToProfile(UserProfile profile) async {
    final storage = ref.read(sessionStorageProvider);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await storage.saveCachedSessions(const []);
    await storage.clearPendingSessions();
    await storage.saveConsent(
      userId: profile.id,
      consentVersion: kConsentVersion,
      accepted: true,
      acceptedAt: nowIso,
    );
    await storage.saveProfile(profile);
    state = ActiveSessionState(
      pendingUserId: profile.id,
      profile: profile,
      consentAccepted: true,
    );
  }

  /// DPDP Right to Erasure:
  /// Attempts `DELETE /api/users/{user_id}`, clears local `shared_preferences`,
  /// resets language to English, and returns state to un-onboarded.
  Future<void> eraseAllData() async {
    final storage = ref.read(sessionStorageProvider);
    final api = ref.read(apiServiceProvider);
    final userId = state.effectiveUserId;

    if (userId != null && userId.isNotEmpty) {
      try {
        await api.deleteUser(userId);
      } catch (_) {
        // Proceed with local erasure even if server is offline.
      }
    }

    await storage.clearAll();
    await ref.read(localeProvider.notifier).setLanguage(AppLanguage.en);

    state = const ActiveSessionState();
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

final sessionStorageProvider = Provider<SessionStorage>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SessionStorage(prefs);
});

final backendHealthProvider = FutureProvider<BackendHealth>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.checkHealth();
});

final activeSessionProvider =
    NotifierProvider<ActiveSessionNotifier, ActiveSessionState>(
  ActiveSessionNotifier.new,
);

/// Fetches sessions for the active user, auto-flushing any pending offline
/// sessions when online and falling back cleanly to `shared_preferences`.
final userSessionsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final session = ref.watch(activeSessionProvider);
  final userId = session.effectiveUserId;
  if (userId == null || userId.isEmpty) return const [];

  final api = ref.watch(apiServiceProvider);
  final storage = ref.watch(sessionStorageProvider);

  // Auto-flush pending offline sessions first.
  final pending = storage.loadPendingSessions();
  if (pending.isNotEmpty) {
    final remaining = <Map<String, dynamic>>[];
    for (final p in pending) {
      try {
        await api.saveAssessmentSession(p);
      } catch (_) {
        remaining.add(p);
      }
    }
    if (remaining.isEmpty) {
      await storage.clearPendingSessions();
    }
  }

  try {
    final remote = await api.listAssessmentSessions(userId);
    await storage.saveCachedSessions(remote);
    return remote;
  } catch (_) {
    return storage.loadCachedSessions();
  }
});
