import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gatimitra/core/l10n/app_strings.dart';
import 'package:gatimitra/core/models/user_profile.dart';
import 'package:gatimitra/core/services/api_service.dart';
import 'package:gatimitra/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fake API service so widget tests run deterministically without a live server.
class _FakeApiService extends ApiService {
  String? lastDeletedUserId;

  @override
  Future<BackendHealth> checkHealth() async {
    return const BackendHealth(
      isConnected: true,
      service: 'GatiMitra API',
      db: 'sqlite',
    );
  }

  @override
  Future<UserProfile> upsertProfile(UserProfile profile) async => profile;

  @override
  Future<ConsentLog> saveConsent({
    required String userId,
    String consentVersion = kConsentVersion,
    required bool accepted,
    String? acceptedAt,
  }) async {
    return ConsentLog(
      id: 'fake-consent-id',
      userId: userId,
      consentVersion: consentVersion,
      accepted: accepted,
      acceptedAt: acceptedAt ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  @override
  Future<void> deleteUser(String userId) async {
    lastDeletedUserId = userId;
  }
}

void main() {
  Future<SharedPreferences> createPrefs([
    Map<String, Object> initialValues = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(initialValues);
    return SharedPreferences.getInstance();
  }

  testWidgets('Onboarding Step 1 switches language live to Hindi & Marathi', (
    WidgetTester tester,
  ) async {
    final prefs = await createPrefs();
    final fakeApi = _FakeApiService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiServiceProvider.overrideWithValue(fakeApi),
        ],
        child: const GatiMitraApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Choose Your Language'), findsOneWidget);

    await tester.tap(find.text('हिंदी'));
    await tester.pumpAndSettle();
    expect(find.text('अपनी भाषा चुनें'), findsOneWidget);

    await tester.tap(find.text('मराठी'));
    await tester.pumpAndSettle();
    expect(find.text('तुमची भाषा निवडा'), findsOneWidget);
  });

  testWidgets(
    'Onboarding Step 2 requires consent, Step 3 Demo Guest opens Home Hub',
    (WidgetTester tester) async {
      final prefs = await createPrefs();
      final fakeApi = _FakeApiService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            apiServiceProvider.overrideWithValue(fakeApi),
          ],
          child: const GatiMitraApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Advance to Step 2 (DPDP Consent)
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Your Privacy & Consent'), findsOneWidget);

      // Try continuing without checking consent box
      await tester.ensureVisible(find.text('Agree & Continue'));
      await tester.tap(find.text('Agree & Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Please tick the box above to continue.'), findsOneWidget);

      // Check consent box and continue to Step 3
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Agree & Continue'));
      await tester.tap(find.text('Agree & Continue'));
      await tester.pumpAndSettle();

      // Step 3: tap 1-Tap Demo Guest
      expect(find.text('1-Tap Demo Guest'), findsOneWidget);
      await tester.tap(find.text('1-Tap Demo Guest'));
      await tester.pumpAndSettle();

      // Verify Home Hub renders greeting, status pill, and 4 cards
      expect(find.text('Namaste, Asha'), findsOneWidget);
      expect(find.text('Backend Connected (FastAPI + SQLite)'), findsOneWidget);
      expect(find.text('Gait Walk Check'), findsOneWidget);
      expect(find.text('Cognitive Mini-Games'), findsOneWidget);
      expect(find.text('Dual-Task Assessment'), findsOneWidget);
      expect(find.text('Wellness Trends & Doctor PDF'), findsOneWidget);

      // Open Settings and test Delete All My Data
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);

      await tester.ensureVisible(find.text('Delete All My Data'));
      await tester.tap(find.text('Delete All My Data'));
      await tester.pumpAndSettle();

      // Confirm deletion dialog
      await tester.tap(find.text('Yes, Delete Everything'));
      await tester.pumpAndSettle();

      expect(fakeApi.lastDeletedUserId, isNotNull);
      expect(find.text('Choose Your Language'), findsOneWidget);
    },
  );
}
