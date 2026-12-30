import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Supported UI languages for GatiMitra.
enum AppLanguage {
  en('en', 'English', 'EN'),
  hi('hi', 'हिंदी', 'हिं'),
  mr('mr', 'मराठी', 'म');

  const AppLanguage(this.code, this.nativeName, this.shortLabel);

  final String code;
  final String nativeName;
  final String shortLabel;

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.en,
    );
  }
}

const String kPreferredLangKey = 'gm_preferred_lang';

/// Overridden in `main()` with a pre-initialized `SharedPreferences` instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

/// Persisted active language controller (`en`, `hi`, `mr`).
class LocaleNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return AppLanguage.fromCode(prefs.getString(kPreferredLangKey));
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = language;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(kPreferredLangKey, language.code);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, AppLanguage>(
  LocaleNotifier.new,
);

/// Current localized strings table derived from [localeProvider].
final appStringsProvider = Provider<AppStrings>((ref) {
  final language = ref.watch(localeProvider);
  return AppStrings.of(language);
});

/// Localized copy for English, Hindi (Devanagari), and Marathi (Devanagari).
///
/// Strictly wellness-safe (no diagnostic claims) per CDSCO 2026 MDSW guidelines.
class AppStrings {
  const AppStrings._(this.language, this._values);

  final AppLanguage language;
  final Map<String, String> _values;

  static AppStrings of(AppLanguage language) {
    switch (language) {
      case AppLanguage.hi:
        return const AppStrings._(AppLanguage.hi, _hi);
      case AppLanguage.mr:
        return const AppStrings._(AppLanguage.mr, _mr);
      case AppLanguage.en:
        return const AppStrings._(AppLanguage.en, _en);
    }
  }

  String _get(String key) => _values[key] ?? _en[key] ?? key;

  // Common / App chrome
  String get appTitle => _get('appTitle');
  String get wellnessSubtitle => _get('wellnessSubtitle');
  String get wellnessIndexTitle => _get('wellnessIndexTitle');
  String get backendConnected => _get('backendConnected');
  String get backendOffline => _get('backendOffline');
  String get backendChecking => _get('backendChecking');
  String get retry => _get('retry');
  String get back => _get('back');
  String get next => _get('next');
  String get cancel => _get('cancel');
  String get stepOf => _get('stepOf');
  String get saving => _get('saving');

  // Onboarding Step 1 — Language
  String get chooseLanguageTitle => _get('chooseLanguageTitle');
  String get chooseLanguageSubtitle => _get('chooseLanguageSubtitle');

  // Onboarding Step 2 — DPDP Consent
  String get consentTitle => _get('consentTitle');
  String get consentDisclosure => _get('consentDisclosure');
  String get consentDetails => _get('consentDetails');
  String get consentCheckboxLabel => _get('consentCheckboxLabel');
  String get consentRequiredHint => _get('consentRequiredHint');
  String get consentAgreeAndContinue => _get('consentAgreeAndContinue');
  String get consentOfflineNote => _get('consentOfflineNote');

  // Onboarding Step 3 — Profile Setup
  String get profileSetupTitle => _get('profileSetupTitle');
  String get profileSetupSubtitle => _get('profileSetupSubtitle');
  String get fullNameLabel => _get('fullNameLabel');
  String get fullNameHint => _get('fullNameHint');
  String get ageLabel => _get('ageLabel');
  String get ageHint => _get('ageHint');
  String get heightLabel => _get('heightLabel');
  String get heightHelper => _get('heightHelper');
  String get roleLabel => _get('roleLabel');
  String get roleSenior => _get('roleSenior');
  String get roleCaregiver => _get('roleCaregiver');
  String get saveAndStart => _get('saveAndStart');
  String get demoGuestButton => _get('demoGuestButton');
  String get demoGuestSubtitle => _get('demoGuestSubtitle');
  String get orDivider => _get('orDivider');
  String get validationName => _get('validationName');
  String get validationAge => _get('validationAge');
  String get validationHeight => _get('validationHeight');
  String get genericError => _get('genericError');

  // Home Hub
  String get greetingPrefix => _get('greetingPrefix');
  String get homeIntro => _get('homeIntro');
  String get yearsOld => _get('yearsOld');
  String get cmUnit => _get('cmUnit');
  String get cardGaitTitle => _get('cardGaitTitle');
  String get cardGaitSubtitle => _get('cardGaitSubtitle');
  String get cardCognitiveTitle => _get('cardCognitiveTitle');
  String get cardCognitiveSubtitle => _get('cardCognitiveSubtitle');
  String get cardDualTaskTitle => _get('cardDualTaskTitle');
  String get cardDualTaskSubtitle => _get('cardDualTaskSubtitle');
  String get cardDashboardTitle => _get('cardDashboardTitle');
  String get cardDashboardSubtitle => _get('cardDashboardSubtitle');
  String get settingsTooltip => _get('settingsTooltip');

  // Settings
  String get settingsTitle => _get('settingsTitle');
  String get activeProfileTitle => _get('activeProfileTitle');
  String get languageSwitcherTitle => _get('languageSwitcherTitle');
  String get privacyTitle => _get('privacyTitle');
  String get privacyBody => _get('privacyBody');
  String get deleteDataButton => _get('deleteDataButton');
  String get deleteDataDescription => _get('deleteDataDescription');
  String get deleteConfirmTitle => _get('deleteConfirmTitle');
  String get deleteConfirmBody => _get('deleteConfirmBody');
  String get deleteConfirmAction => _get('deleteConfirmAction');

  // Placeholders
  String get comingSoonBadge => _get('comingSoonBadge');
  String get placeholderBody => _get('placeholderBody');
  String get backToHome => _get('backToHome');
  String get disclaimerFooter => _get('disclaimerFooter');

  // Phase 3 — Gait & Balance Module
  String get gaitHubTitle => _get('gaitHubTitle');
  String get modeCameraTab => _get('modeCameraTab');
  String get modeImuTab => _get('modeImuTab');
  String get privacyAiBadge => _get('privacyAiBadge');
  String get sampleStreamButton => _get('sampleStreamButton');
  String get sampleStreamActive => _get('sampleStreamActive');
  String get framingHint => _get('framingHint');
  String get framingReady => _get('framingReady');
  String get startWalkCheck => _get('startWalkCheck');
  String get stopCheck => _get('stopCheck');
  String get getReadyLabel => _get('getReadyLabel');
  String get walkNowLabel => _get('walkNowLabel');
  String get ttsWalkReady => _get('ttsWalkReady');
  String get ttsWalkStart => _get('ttsWalkStart');
  String get ttsWalkDone => _get('ttsWalkDone');
  String get cameraUnavailable => _get('cameraUnavailable');
  String get useSampleStreamHint => _get('useSampleStreamHint');
  String get imuTitle => _get('imuTitle');
  String get imuInstructions => _get('imuInstructions');
  String get startSwayCheck => _get('startSwayCheck');
  String get sensorUnavailableNotice => _get('sensorUnavailableNotice');
  String get simulateSensorButton => _get('simulateSensorButton');
  String get steadyBaseline => _get('steadyBaseline');
  String get mildVariation => _get('mildVariation');
  String get metricGaitSpeed => _get('metricGaitSpeed');
  String get metricCadence => _get('metricCadence');
  String get metricSymmetry => _get('metricSymmetry');
  String get metricStrideCv => _get('metricStrideCv');
  String get metricStability => _get('metricStability');
  String get metricSteps => _get('metricSteps');
  String get unitMps => _get('unitMps');
  String get unitSpm => _get('unitSpm');
  String get savedToLog => _get('savedToLog');
  String get savingToLog => _get('savingToLog');
  String get saveOfflineNotice => _get('saveOfflineNotice');
  String get runAgain => _get('runAgain');
  String get resultTitleWalk => _get('resultTitleWalk');
  String get resultTitleSway => _get('resultTitleSway');
  String get sampleDataTag => _get('sampleDataTag');

  // Phase 4 — Cognitive Mini-Games
  String get cogHubTitle => _get('cogHubTitle');
  String get cogHubIntro => _get('cogHubIntro');
  String get cogCombinedTitle => _get('cogCombinedTitle');
  String get cogCombinedSubtitle => _get('cogCombinedSubtitle');
  String get cogReactionTitle => _get('cogReactionTitle');
  String get cogReactionSubtitle => _get('cogReactionSubtitle');
  String get cogDigitTitle => _get('cogDigitTitle');
  String get cogDigitSubtitle => _get('cogDigitSubtitle');
  String get rtWaitLabel => _get('rtWaitLabel');
  String get rtTapNowLabel => _get('rtTapNowLabel');
  String get rtTooEarlyLabel => _get('rtTooEarlyLabel');
  String get rtRoundLabel => _get('rtRoundLabel');
  String get rtStartButton => _get('rtStartButton');
  String get rtInstruction => _get('rtInstruction');
  String get dsInstruction => _get('dsInstruction');
  String get dsWatchListen => _get('dsWatchListen');
  String get dsEnterDigits => _get('dsEnterDigits');
  String get dsSubmit => _get('dsSubmit');
  String get dsClear => _get('dsClear');
  String get dsAttemptLabel => _get('dsAttemptLabel');
  String get dsLengthLabel => _get('dsLengthLabel');
  String get dsStartButton => _get('dsStartButton');
  String get dsCorrectFeedback => _get('dsCorrectFeedback');
  String get dsTryAgainFeedback => _get('dsTryAgainFeedback');
  String get cogResultTitle => _get('cogResultTitle');
  String get steadyFocus => _get('steadyFocus');
  String get metricMedianReaction => _get('metricMedianReaction');
  String get metricDigitSpan => _get('metricDigitSpan');
  String get metricAccuracy => _get('metricAccuracy');
  String get metricConsistency => _get('metricConsistency');
  String get unitMs => _get('unitMs');
  String get unitDigits => _get('unitDigits');

  // Phase 4 — Safe Dual-Task Assessment
  String get dtHubTitle => _get('dtHubTitle');
  String get dtSafetyTitle => _get('dtSafetyTitle');
  String get dtSafetyCheckFloor => _get('dtSafetyCheckFloor');
  String get dtSafetyCheckCaregiver => _get('dtSafetyCheckCaregiver');
  String get dtStartWalking => _get('dtStartWalking');
  String get dtSwitchSeated => _get('dtSwitchSeated');
  String get dtBaselineTitle => _get('dtBaselineTitle');
  String get dtBaselineSubtitle => _get('dtBaselineSubtitle');
  String get dtUseTodayBaseline => _get('dtUseTodayBaseline');
  String get dtRunFreshBaseline => _get('dtRunFreshBaseline');
  String get dtWalkStepTitle => _get('dtWalkStepTitle');
  String get dtSeatedStepTitle => _get('dtSeatedStepTitle');
  String get dtPromptLabel => _get('dtPromptLabel');
  String get dtCorrectBtn => _get('dtCorrectBtn');
  String get dtMissedBtn => _get('dtMissedBtn');
  String get dtFinishBtn => _get('dtFinishBtn');
  String get dtStartSeatedBtn => _get('dtStartSeatedBtn');
  String get dtResultTitle => _get('dtResultTitle');
  String get dtSingleSpeed => _get('dtSingleSpeed');
  String get dtDualSpeed => _get('dtDualSpeed');
  String get dtCostLabel => _get('dtCostLabel');
  String get dtCogAccuracy => _get('dtCogAccuracy');
  String get dtLowLoadPill => _get('dtLowLoadPill');
  String get dtModerateLoadPill => _get('dtModerateLoadPill');
  String get dtSeatedTag => _get('dtSeatedTag');
  String get dtPrompt1 => _get('dtPrompt1');
  String get dtPrompt2 => _get('dtPrompt2');
  String get dtPrompt3 => _get('dtPrompt3');

  // Phase 5 — Dashboard, PDF & Clinician Share
  String get dashTitle => _get('dashTitle');
  String get tierBaselineSteady => _get('tierBaselineSteady');
  String get tierWatchTrend => _get('tierWatchTrend');
  String get tierConsultSpecialist => _get('tierConsultSpecialist');
  String get dashBaselineVsToday => _get('dashBaselineVsToday');
  String get dashFactorBreakdown => _get('dashFactorBreakdown');
  String get dashLongitudinalTrends => _get('dashLongitudinalTrends');
  String get dashPersonalBaseline => _get('dashPersonalBaseline');
  String get dashRecentActivity => _get('dashRecentActivity');
  String get dashNoDataPrompt => _get('dashNoDataPrompt');
  String get dashNeedMoreForTrend => _get('dashNeedMoreForTrend');
  String get dashDownloadPdf => _get('dashDownloadPdf');
  String get dashShareDoctor => _get('dashShareDoctor');
  String get dashLinkCopied => _get('dashLinkCopied');
  String get dashPreviewDoctorView => _get('dashPreviewDoctorView');
  String get chipGaitSpeed => _get('chipGaitSpeed');
  String get chipDualTaskCost => _get('chipDualTaskCost');
  String get chipReactionTime => _get('chipReactionTime');
  String get shareScreenTitle => _get('shareScreenTitle');
  String get shareReadOnlyBadge => _get('shareReadOnlyBadge');
  String get shareExpiresLabel => _get('shareExpiresLabel');
  String get shareDisclaimer => _get('shareDisclaimer');

  // Phase 6 — Demo Switcher & Caregiver Summary
  String get demoSwitcherTitle => _get('demoSwitcherTitle');
  String get demoSwitcherSubtitle => _get('demoSwitcherSubtitle');
  String get demoStableButton => _get('demoStableButton');
  String get demoDriftButton => _get('demoDriftButton');
  String get caregiverSummaryTitle => _get('caregiverSummaryTitle');
  String get zeroPiiChip => _get('zeroPiiChip');
  String get listenAloud => _get('listenAloud');
  String get stopListening => _get('stopListening');
  String get refreshSummary => _get('refreshSummary');

  // Bento Redesign additions (EN / HI / MR)
  String get splashHeadline => _get('splashHeadline');
  String get splashSubcopy => _get('splashSubcopy');
  String get getStarted => _get('getStarted');
  String get splashHighlightWalk => _get('splashHighlightWalk');
  String get splashHighlightFamily => _get('splashHighlightFamily');
  String get splashPrivacyFootnote => _get('splashPrivacyFootnote');
  String get onDeviceAiReady => _get('onDeviceAiReady');
  String get statCheckIns => _get('statCheckIns');
  String get statWeeklyStreak => _get('statWeeklyStreak');
  String get statAvgSpeed => _get('statAvgSpeed');
  String get wellnessIndexShort => _get('wellnessIndexShort');
  String get thisWeekLabel => _get('thisWeekLabel');
  String get daysUnit => _get('daysUnit');
  String get quickCheckInTitle => _get('quickCheckInTitle');
  String get navHome => _get('navHome');
  String get navTrends => _get('navTrends');
  String get navGames => _get('navGames');
  String get navSettings => _get('navSettings');
  String get shortWalkCheck => _get('shortWalkCheck');
  String get shortCognitive => _get('shortCognitive');
  String get shortDualTask => _get('shortDualTask');
  String get shortTrendsPdf => _get('shortTrendsPdf');
  String get tabDualTask => _get('tabDualTask');
  String get tabReaction => _get('tabReaction');
  String get factorBreakdownShort => _get('factorBreakdownShort');
  String get weightedIndexLabel => _get('weightedIndexLabel');
  String get fullBodyInFrame => _get('fullBodyInFrame');
  String get placePhoneGuide => _get('placePhoneGuide');

  static const Map<String, String> _en = {
    'appTitle': 'GatiMitra',
    'wellnessSubtitle': 'Preventive Wellness Companion',
    'wellnessIndexTitle': 'Mobility & Cognitive Wellness Index',
    'backendConnected': 'Backend Connected (FastAPI + SQLite)',
    'backendOffline': 'Backend Offline',
    'backendChecking': 'Checking Backend...',
    'retry': 'Retry',
    'back': 'Back',
    'next': 'Continue',
    'cancel': 'Cancel',
    'stepOf': 'Step',
    'saving': 'Please wait...',
    'chooseLanguageTitle': 'Choose Your Language',
    'chooseLanguageSubtitle': 'You can change this anytime in Settings.',
    'consentTitle': 'Your Privacy & Consent',
    'consentDisclosure':
        'Camera video is processed strictly on your device and never saved or uploaded. Only numeric wellness scores are stored.',
    'consentDetails':
        'Under DPDP readiness guidelines, we store only your basic profile, numeric wellness trends, and this consent timestamp. You can erase all your data anytime from Settings.',
    'consentCheckboxLabel':
        'I understand and agree to share only numeric wellness scores and my consent record.',
    'consentRequiredHint': 'Please tick the box above to continue.',
    'consentAgreeAndContinue': 'Agree & Continue',
    'consentOfflineNote':
        'Consent saved on this device. Will sync when the backend is reachable.',
    'profileSetupTitle': 'Set Up Your Profile',
    'profileSetupSubtitle':
        'Helps personalize your Mobility & Cognitive Wellness Index baseline trend.',
    'fullNameLabel': 'Full Name',
    'fullNameHint': 'e.g. Asha Kulkarni',
    'ageLabel': 'Age (years)',
    'ageHint': 'e.g. 68',
    'heightLabel': 'Height (cm)',
    'heightHelper': 'Used to calibrate step length',
    'roleLabel': 'Who is using GatiMitra?',
    'roleSenior': 'Senior',
    'roleCaregiver': 'Caregiver',
    'saveAndStart': 'Save & Go to Home',
    'demoGuestButton': '1-Tap Demo Guest',
    'demoGuestSubtitle': 'Asha Kulkarni, 68 yrs, 158 cm (for quick preview)',
    'orDivider': 'OR',
    'validationName': 'Please enter your full name.',
    'validationAge': 'Please enter a valid age (18–110).',
    'validationHeight': 'Please enter a valid height in cm (100–220).',
    'genericError': 'Could not connect to the backend. Please try again.',
    'greetingPrefix': 'Namaste',
    'homeIntro': 'Choose a calm wellness check to track your baseline trend.',
    'yearsOld': 'yrs',
    'cmUnit': 'cm',
    'cardGaitTitle': 'Gait Walk Check',
    'cardGaitSubtitle': 'Short walk check using on-device pose or motion sensors',
    'cardCognitiveTitle': 'Cognitive Mini-Games',
    'cardCognitiveSubtitle': 'Simple reaction and memory check-in activities',
    'cardDualTaskTitle': 'Dual-Task Assessment',
    'cardDualTaskSubtitle': 'Combined walking and thinking wellness check',
    'cardDashboardTitle': 'Wellness Trends & Doctor PDF',
    'cardDashboardSubtitle': 'View your baseline trend and share with your doctor',
    'settingsTooltip': 'Settings',
    'settingsTitle': 'Settings',
    'activeProfileTitle': 'Active Profile',
    'languageSwitcherTitle': 'Language',
    'privacyTitle': 'Privacy & DPDP Control',
    'privacyBody':
        'Raw camera frames stay strictly in device memory and are discarded immediately. Only numeric metrics and consent logs are saved.',
    'deleteDataButton': 'Delete All My Data',
    'deleteDataDescription':
        'Permanently erase your profile, consent log, wellness sessions, and share links.',
    'deleteConfirmTitle': 'Delete All Your Data?',
    'deleteConfirmBody':
        'This will permanently remove your profile, consent records, and wellness scores from this device and the server. This cannot be undone.',
    'deleteConfirmAction': 'Yes, Delete Everything',
    'comingSoonBadge': 'Coming in next phase',
    'placeholderBody':
        'This wellness module is ready to be connected in the upcoming phase. Your profile and language preferences are already saved.',
    'backToHome': 'Back to Home',
    'disclaimerFooter':
        'Preventive wellness tool only. Discuss your baseline trend with your doctor.',
    'gaitHubTitle': 'Gait & Balance Check',
    'modeCameraTab': 'Camera Walk',
    'modeImuTab': 'Balance Sway',
    'privacyAiBadge': 'On-device AI • No video saved',
    'sampleStreamButton': 'Test with Sample Walk Stream',
    'sampleStreamActive': 'Sample Walk Active',
    'framingHint': 'Step back so head to ankles are visible',
    'framingReady': 'Ready — full body detected',
    'startWalkCheck': 'Start 5s Walk Check',
    'stopCheck': 'Stop',
    'getReadyLabel': 'Get ready',
    'walkNowLabel': 'Walk comfortably',
    'ttsWalkReady': 'Get ready to walk comfortably for five seconds.',
    'ttsWalkStart': 'Begin walking now.',
    'ttsWalkDone': 'Well done. Your wellness check is complete.',
    'cameraUnavailable': 'Camera preview is unavailable on this device.',
    'useSampleStreamHint': 'You can test with the sample walk stream above.',
    'imuTitle': 'Seated / Pocket Balance Check',
    'imuInstructions':
        'Hold the phone steady near your waist or pocket while seated or standing safely for 15 seconds.',
    'startSwayCheck': 'Start 15s Balance Check',
    'sensorUnavailableNotice':
        'Hardware motion sensors are not available in this desktop browser.',
    'simulateSensorButton': 'Simulate Phone Sensor Test',
    'steadyBaseline': 'Steady Baseline',
    'mildVariation': 'Mild Variation',
    'metricGaitSpeed': 'Gait Speed',
    'metricCadence': 'Cadence',
    'metricSymmetry': 'Step Symmetry',
    'metricStrideCv': 'Stride Variability',
    'metricStability': 'Stability Score',
    'metricSteps': 'Steps Detected',
    'unitMps': 'm/s',
    'unitSpm': 'steps/min',
    'savedToLog': 'Saved to Wellness Log',
    'savingToLog': 'Saving to Wellness Log...',
    'saveOfflineNotice': 'Backend offline — tap to retry saving.',
    'runAgain': 'Run Again',
    'resultTitleWalk': 'Walk Check Summary',
    'resultTitleSway': 'Balance Sway Summary',
    'sampleDataTag': 'Sample preview stream',
    'cogHubTitle': 'Cognitive Mini-Games',
    'cogHubIntro': 'Choose a calm 2-minute check-in or play either activity individually.',
    'cogCombinedTitle': '2-Minute Combined Check-In',
    'cogCombinedSubtitle': 'Reaction Time + Digit Span Memory',
    'cogReactionTitle': 'Reaction Time',
    'cogReactionSubtitle': '5 quick taps when the circle turns green',
    'cogDigitTitle': 'Digit Span Memory',
    'cogDigitSubtitle': 'Listen and repeat 3 to 7 spoken digits',
    'rtWaitLabel': 'Wait...',
    'rtTapNowLabel': 'TAP NOW!',
    'rtTooEarlyLabel': 'Too early — wait for green',
    'rtRoundLabel': 'Round',
    'rtStartButton': 'Start Reaction Check',
    'rtInstruction': 'Wait for the circle to turn bright green, then tap as quickly as you comfortably can.',
    'dsInstruction': 'Listen carefully and watch each number shown for 1 second, then tap the digits in the same order.',
    'dsWatchListen': 'Watch & listen...',
    'dsEnterDigits': 'Enter the digits in order',
    'dsSubmit': 'Submit',
    'dsClear': 'Clear',
    'dsAttemptLabel': 'Attempt',
    'dsLengthLabel': 'Digits',
    'dsStartButton': 'Start Memory Check',
    'dsCorrectFeedback': 'Well done!',
    'dsTryAgainFeedback': 'No worries — let us try once more.',
    'cogResultTitle': 'Cognitive Check-In Summary',
    'steadyFocus': 'Steady Focus',
    'metricMedianReaction': 'Median Reaction',
    'metricDigitSpan': 'Max Digit Span',
    'metricAccuracy': 'Recall Accuracy',
    'metricConsistency': 'Consistency',
    'unitMs': 'ms',
    'unitDigits': 'digits',
    'dtHubTitle': 'Dual-Task Assessment',
    'dtSafetyTitle': 'Quick Safety Check',
    'dtSafetyCheckFloor': 'Clear 3–4 m flat floor space (no rugs or wires)',
    'dtSafetyCheckCaregiver': 'Caregiver or sturdy support is nearby',
    'dtStartWalking': 'Start Walking Dual-Task (Caregiver Confirmed)',
    'dtSwitchSeated': 'Switch to Seated Dual-Task (High Fall-Risk Safe)',
    'dtBaselineTitle': 'Step 1: Single-Task Baseline',
    'dtBaselineSubtitle': 'We compare your normal walk speed with walking while thinking aloud.',
    'dtUseTodayBaseline': "Use Today's Baseline Walk",
    'dtRunFreshBaseline': 'Run Fresh 5s Baseline Walk',
    'dtWalkStepTitle': 'Step 2: Walk & Think Aloud',
    'dtSeatedStepTitle': 'Seated Safe Dual-Task',
    'dtPromptLabel': 'Speaking Prompt',
    'dtCorrectBtn': 'Correct (+1)',
    'dtMissedBtn': 'Missed / Paused',
    'dtFinishBtn': 'Finish & View Summary',
    'dtStartSeatedBtn': 'Start Seated Dual-Task',
    'dtResultTitle': 'Dual-Task Summary',
    'dtSingleSpeed': 'Single-Task Speed',
    'dtDualSpeed': 'Dual-Task Speed',
    'dtCostLabel': 'Dual-Task Cost',
    'dtCogAccuracy': 'Cognitive Accuracy',
    'dtLowLoadPill': 'Low Cognitive-Motor Load',
    'dtModerateLoadPill': 'Moderate Load — Track Trend',
    'dtSeatedTag': 'Seated Safe Mode',
    'dtPrompt1': 'Count backwards by 3 starting from 50.',
    'dtPrompt2': 'Name 3 fruits you enjoy eating.',
    'dtPrompt3': 'Name 3 cities or towns in India.',
    'dashTitle': 'Wellness Trends & PDF',
    'tierBaselineSteady': 'Baseline Steady',
    'tierWatchTrend': 'Watch Trend',
    'tierConsultSpecialist': 'Consult a Specialist',
    'dashBaselineVsToday': 'Baseline vs Today',
    'dashFactorBreakdown': 'Explainable Factor Breakdown',
    'dashLongitudinalTrends': 'Longitudinal Trends',
    'dashPersonalBaseline': 'Personal Baseline',
    'dashRecentActivity': 'Recent Activity Log',
    'dashNoDataPrompt': 'Complete your first wellness check to see your Mobility & Cognitive Wellness Index.',
    'dashNeedMoreForTrend': 'Take one more check-in to plot your personal trend line.',
    'dashDownloadPdf': 'Download Doctor PDF',
    'dashShareDoctor': 'Share with Doctor',
    'dashLinkCopied': 'Share link copied to clipboard!',
    'dashPreviewDoctorView': 'Preview Doctor View',
    'chipGaitSpeed': 'Gait Speed',
    'chipDualTaskCost': 'Dual-Task Cost',
    'chipReactionTime': 'Reaction Time',
    'shareScreenTitle': 'Clinician Summary',
    'shareReadOnlyBadge': 'Read-Only Snapshot',
    'shareExpiresLabel': 'Expires',
    'shareDisclaimer': 'Wellness tracking summary only — not a medical diagnosis. Please review with a registered medical practitioner.',
    'demoSwitcherTitle': 'Hackathon Demo Switcher',
    'demoSwitcherSubtitle': 'Load 30 days of realistic numeric sessions in 1 tap.',
    'demoStableButton': 'Load 30-Day Stable Profile (Ramesh, 68)',
    'demoDriftButton': 'Load 30-Day Drift Profile (Sunita, 72)',
    'caregiverSummaryTitle': 'Caregiver Wellness Summary',
    'zeroPiiChip': 'Zero PII sent',
    'listenAloud': 'Listen Aloud',
    'stopListening': 'Stop Audio',
    'refreshSummary': 'Refresh',
    'splashHeadline': 'Helping you move steady, every day',
    'splashSubcopy':
        'Gentle daily mobility and focus check-ins built for seniors and families. Everything stays private on your phone.',
    'getStarted': 'Get Started',
    'splashHighlightWalk': '2-min walks',
    'splashHighlightFamily': 'Family calm',
    'splashPrivacyFootnote': 'Private on-device • Zero cloud video',
    'onDeviceAiReady': 'On-device AI Ready',
    'statCheckIns': 'Check-ins',
    'statWeeklyStreak': 'Weekly Streak',
    'statAvgSpeed': 'Avg Speed',
    'wellnessIndexShort': 'Wellness Index',
    'thisWeekLabel': 'This Week',
    'daysUnit': 'days',
    'quickCheckInTitle': 'Quick Check-In',
    'navHome': 'Home',
    'navTrends': 'Trends',
    'navGames': 'Games',
    'navSettings': 'Settings',
    'shortWalkCheck': 'Walk Check',
    'shortCognitive': 'Cognitive Games',
    'shortDualTask': 'Dual-Task',
    'shortTrendsPdf': 'Trends & PDF',
    'tabDualTask': 'Dual-Task',
    'tabReaction': 'Reaction',
    'factorBreakdownShort': 'Factor Breakdown',
    'weightedIndexLabel': 'Weighted Index',
    'fullBodyInFrame': 'Full body in frame',
    'placePhoneGuide':
        'Place your phone upright 6 feet away on a steady surface, then walk naturally at your comfort pace.',
  };

  static const Map<String, String> _hi = {
    'appTitle': 'गतिमित्र',
    'wellnessSubtitle': 'निवारक स्वास्थ्य साथी',
    'wellnessIndexTitle': 'गतिशीलता और संज्ञानात्मक वेलनेस इंडेक्स',
    'backendConnected': 'बैकएंड कनेक्टेड (FastAPI + SQLite)',
    'backendOffline': 'बैकएंड ऑफलाइन',
    'backendChecking': 'बैकएंड जांच हो रही है...',
    'retry': 'पुनः प्रयास करें',
    'back': 'पीछे',
    'next': 'आगे बढ़ें',
    'cancel': 'रद्द करें',
    'stepOf': 'चरण',
    'saving': 'कृपया प्रतीक्षा करें...',
    'chooseLanguageTitle': 'अपनी भाषा चुनें',
    'chooseLanguageSubtitle': 'आप इसे सेटिंग्स में कभी भी बदल सकते हैं।',
    'consentTitle': 'आपकी गोपनीयता और सहमति',
    'consentDisclosure':
        'कैमरा वीडियो केवल आपके फ़ोन पर प्रोसेस होता है और कभी भी सहेजा या अपलोड नहीं किया जाता। केवल संख्यात्मक वेलनेस स्कोर सहेजे जाते हैं।',
    'consentDetails':
        'DPDP सुरक्षा के तहत हम केवल आपकी बुनियादी प्रोफ़ाइल, संख्यात्मक वेलनेस ट्रेंड और इस सहमति का समय सहेजते हैं। आप सेटिंग्स से कभी भी अपना पूरा डेटा हटा सकते हैं।',
    'consentCheckboxLabel':
        'मैं समझता/समझती हूँ और केवल संख्यात्मक वेलनेस स्कोर तथा सहमति रिकॉर्ड सहेजने की अनुमति देता/देती हूँ।',
    'consentRequiredHint': 'आगे बढ़ने के लिए कृपया ऊपर दिया बॉक्स चुनें।',
    'consentAgreeAndContinue': 'सहमत हूँ और आगे बढ़ें',
    'consentOfflineNote':
        'सहमति इस डिवाइस पर सहेजी गई है। बैकएंड उपलब्ध होने पर सिंक हो जाएगी।',
    'profileSetupTitle': 'अपनी प्रोफ़ाइल बनाएं',
    'profileSetupSubtitle':
        'यह आपके वेलनेस इंडेक्स बेसलाइन ट्रेंड को व्यक्तिगत बनाने में मदद करता है।',
    'fullNameLabel': 'पूरा नाम',
    'fullNameHint': 'जैसे आशा कुलकर्णी',
    'ageLabel': 'उम्र (वर्ष)',
    'ageHint': 'जैसे 68',
    'heightLabel': 'लंबाई (सेमी)',
    'heightHelper': 'कदम की लंबाई कैलिब्रेट करने के लिए उपयोगी',
    'roleLabel': 'गतिमित्र का उपयोग कौन कर रहा है?',
    'roleSenior': 'वरिष्ठ नागरिक',
    'roleCaregiver': 'देखभालकर्ता',
    'saveAndStart': 'सहेजें और होम पर जाएं',
    'demoGuestButton': '1-टैप डेमो गेस्ट',
    'demoGuestSubtitle': 'आशा कुलकर्णी, 68 वर्ष, 158 सेमी (तुरंत देखें)',
    'orDivider': 'या',
    'validationName': 'कृपया अपना पूरा नाम लिखें।',
    'validationAge': 'कृपया सही उम्र दर्ज करें (18–110)।',
    'validationHeight': 'कृपया सेमी में सही लंबाई दर्ज करें (100–220)।',
    'genericError': 'बैकएंड से जुड़ नहीं पाए। कृपया फिर कोशिश करें।',
    'greetingPrefix': 'नमस्ते',
    'homeIntro': 'अपना बेसलाइन ट्रेंड देखने के लिए एक सरल वेलनेस गतिविधि चुनें।',
    'yearsOld': 'वर्ष',
    'cmUnit': 'सेमी',
    'cardGaitTitle': 'चाल जांच (Gait Walk)',
    'cardGaitSubtitle': 'ऑन-डिवाइस पोज़ या मोशन सेंसर से छोटी वॉक जांच',
    'cardCognitiveTitle': 'संज्ञानात्मक मिनी-गेम',
    'cardCognitiveSubtitle': 'सरल प्रतिक्रिया और स्मृति अभ्यास गतिविधियाँ',
    'cardDualTaskTitle': 'डुअल-टास्क मूल्यांकन',
    'cardDualTaskSubtitle': 'चलने और सोचने का संयुक्त वेलनेस अभ्यास',
    'cardDashboardTitle': 'वेलनेस ट्रेंड और डॉक्टर PDF',
    'cardDashboardSubtitle': 'अपना बेसलाइन ट्रेंड देखें और डॉक्टर के साथ साझा करें',
    'settingsTooltip': 'सेटिंग्स',
    'settingsTitle': 'सेटिंग्स',
    'activeProfileTitle': 'सक्रिय प्रोफ़ाइल',
    'languageSwitcherTitle': 'भाषा',
    'privacyTitle': 'गोपनीयता और DPDP नियंत्रण',
    'privacyBody':
        'कैमरा फ़्रेम केवल डिवाइस मेमोरी में प्रोसेस होकर तुरंत हट जाते हैं। केवल संख्यात्मक स्कोर और सहमति रिकॉर्ड सहेजे जाते हैं।',
    'deleteDataButton': 'मेरा सारा डेटा हटाएं',
    'deleteDataDescription':
        'अपनी प्रोफ़ाइल, सहमति रिकॉर्ड, वेलनेस सेशन और शेयर लिंक स्थायी रूप से हटाएं।',
    'deleteConfirmTitle': 'क्या आप अपना सारा डेटा हटाना चाहते हैं?',
    'deleteConfirmBody':
        'इससे आपकी प्रोफ़ाइल, सहमति रिकॉर्ड और वेलनेस स्कोर इस डिवाइस और सर्वर से स्थायी रूप से हट जाएंगे।',
    'deleteConfirmAction': 'हाँ, सब हटाएं',
    'comingSoonBadge': 'अगले चरण में उपलब्ध',
    'placeholderBody':
        'यह वेलनेस मॉड्यूल अगले चरण में जोड़ा जाएगा। आपकी प्रोफ़ाइल और भाषा पसंद सहेजी जा चुकी है।',
    'backToHome': 'होम पर वापस जाएं',
    'disclaimerFooter':
        'यह केवल निवारक वेलनेस टूल है। अपना बेसलाइन ट्रेंड डॉक्टर से साझा करें।',
    'gaitHubTitle': 'चाल और संतुलन जांच',
    'modeCameraTab': 'कैमरा वॉक',
    'modeImuTab': 'संतुलन स्वे',
    'privacyAiBadge': 'ऑन-डिवाइस AI • कोई वीडियो सेव नहीं',
    'sampleStreamButton': 'सैंपल वॉक स्ट्रीम से टेस्ट करें',
    'sampleStreamActive': 'सैंपल वॉक चालू',
    'framingHint': 'थोड़ा पीछे जाएं ताकि सिर से टखनों तक दिखे',
    'framingReady': 'तैयार — पूरा शरीर दिखाई दे रहा है',
    'startWalkCheck': '5 सेकंड वॉक जांच शुरू करें',
    'stopCheck': 'रोकें',
    'getReadyLabel': 'तैयार रहें',
    'walkNowLabel': 'आराम से चलें',
    'ttsWalkReady': 'पाँच सेकंड आराम से चलने के लिए तैयार हो जाएं।',
    'ttsWalkStart': 'अब चलना शुरू करें।',
    'ttsWalkDone': 'बहुत अच्छा। आपकी वेलनेस जांच पूरी हुई।',
    'cameraUnavailable': 'इस डिवाइस पर कैमरा प्रीव्यू उपलब्ध नहीं है।',
    'useSampleStreamHint': 'आप ऊपर दिए सैंपल वॉक स्ट्रीम से टेस्ट कर सकते हैं।',
    'imuTitle': 'बैठे / पॉकेट संतुलन जांच',
    'imuInstructions':
        '15 सेकंड के लिए फ़ोन को कमर या जेब के पास स्थिर रखें और सुरक्षित रूप से बैठें या खड़े रहें।',
    'startSwayCheck': '15 सेकंड संतुलन जांच शुरू करें',
    'sensorUnavailableNotice':
        'इस डेस्कटॉप ब्राउज़र में मोशन सेंसर उपलब्ध नहीं हैं।',
    'simulateSensorButton': 'फ़ोन सेंसर टेस्ट सिमुलेट करें',
    'steadyBaseline': 'स्थिर बेसलाइन',
    'mildVariation': 'हल्का अंतर',
    'metricGaitSpeed': 'चाल गति',
    'metricCadence': 'कैडेंस',
    'metricSymmetry': 'कदम संतुलन',
    'metricStrideCv': 'स्ट्राइड भिन्नता',
    'metricStability': 'स्थिरता स्कोर',
    'metricSteps': 'पहचाने गए कदम',
    'unitMps': 'मी/से',
    'unitSpm': 'कदम/मिनट',
    'savedToLog': 'वेलनेस लॉग में सहेजा गया',
    'savingToLog': 'वेलनेस लॉग में सहेज रहे हैं...',
    'saveOfflineNotice': 'बैकएंड ऑफलाइन — सहेजने के लिए पुनः प्रयास करें।',
    'runAgain': 'फिर से करें',
    'resultTitleWalk': 'वॉक जांच सारांश',
    'resultTitleSway': 'संतुलन स्वे सारांश',
    'sampleDataTag': 'सैंपल प्रीव्यू स्ट्रीम',
    'cogHubTitle': 'संज्ञानात्मक मिनी-गेम',
    'cogHubIntro': '2 मिनट की संयुक्त जांच चुनें या कोई एक गतिविधि खेलें।',
    'cogCombinedTitle': '2-मिनट संयुक्त चेक-इन',
    'cogCombinedSubtitle': 'प्रतिक्रिया समय + संख्या स्मृति',
    'cogReactionTitle': 'प्रतिक्रिया समय',
    'cogReactionSubtitle': 'गोला हरा होने पर 5 बार टैप करें',
    'cogDigitTitle': 'संख्या स्मृति (Digit Span)',
    'cogDigitSubtitle': '3 से 7 बोली गई संख्याएँ सुनें और दोहराएँ',
    'rtWaitLabel': 'प्रतीक्षा करें...',
    'rtTapNowLabel': 'अभी टैप करें!',
    'rtTooEarlyLabel': 'जल्दी हो गया — हरे रंग की प्रतीक्षा करें',
    'rtRoundLabel': 'राउंड',
    'rtStartButton': 'प्रतिक्रिया जांच शुरू करें',
    'rtInstruction': 'गोला हरा होने की प्रतीक्षा करें, फिर आराम से जल्दी टैप करें।',
    'dsInstruction': 'प्रत्येक अंक को ध्यान से सुनें और देखें, फिर उसी क्रम में दर्ज करें।',
    'dsWatchListen': 'देखें और सुनें...',
    'dsEnterDigits': 'अंक सही क्रम में दर्ज करें',
    'dsSubmit': 'जमा करें',
    'dsClear': 'हटाएं',
    'dsAttemptLabel': 'प्रयास',
    'dsLengthLabel': 'अंक',
    'dsStartButton': 'स्मृति जांच शुरू करें',
    'dsCorrectFeedback': 'बहुत बढ़िया!',
    'dsTryAgainFeedback': 'कोई बात नहीं — एक बार फिर कोशिश करें।',
    'cogResultTitle': 'संज्ञानात्मक जांच सारांश',
    'steadyFocus': 'स्थिर ध्यान',
    'metricMedianReaction': 'मध्यम प्रतिक्रिया',
    'metricDigitSpan': 'अधिकतम संख्या क्रम',
    'metricAccuracy': 'सही उत्तर दर',
    'metricConsistency': 'निरंतरता',
    'unitMs': 'मिसे',
    'unitDigits': 'अंक',
    'dtHubTitle': 'डुअल-टास्क मूल्यांकन',
    'dtSafetyTitle': 'त्वरित सुरक्षा जांच',
    'dtSafetyCheckFloor': '3–4 मीटर समतल खाली फर्श (कालीन/तार नहीं)',
    'dtSafetyCheckCaregiver': 'देखभालकर्ता या मजबूत सहारा पास में है',
    'dtStartWalking': 'वॉकिंग डुअल-टास्क शुरू करें (देखभालकर्ता द्वारा पुष्टि)',
    'dtSwitchSeated': 'बैठे हुए डुअल-टास्क पर स्विच करें (सुरक्षित विकल्प)',
    'dtBaselineTitle': 'चरण 1: सामान्य चाल बेसलाइन',
    'dtBaselineSubtitle': 'हम आपकी सामान्य चाल की तुलना सोचते हुए चलने से करते हैं।',
    'dtUseTodayBaseline': 'आज की बेसलाइन चाल उपयोग करें',
    'dtRunFreshBaseline': 'नई 5 सेकंड बेसलाइन चाल करें',
    'dtWalkStepTitle': 'चरण 2: चलें और बोलकर सोचें',
    'dtSeatedStepTitle': 'सुरक्षित बैठा हुआ डुअल-टास्क',
    'dtPromptLabel': 'बोलने का प्रश्न',
    'dtCorrectBtn': 'सही (+1)',
    'dtMissedBtn': 'चूका / रुका',
    'dtFinishBtn': 'समाप्त करें और सारांश देखें',
    'dtStartSeatedBtn': 'बैठा हुआ डुअल-टास्क शुरू करें',
    'dtResultTitle': 'डुअल-टास्क सारांश',
    'dtSingleSpeed': 'सामान्य चाल गति',
    'dtDualSpeed': 'डुअल-टास्क गति',
    'dtCostLabel': 'डुअल-टास्क लागत',
    'dtCogAccuracy': 'संज्ञानात्मक सटीकता',
    'dtLowLoadPill': 'कम संज्ञानात्मक-मोटर भार',
    'dtModerateLoadPill': 'मध्यम भार — ट्रेंड देखें',
    'dtSeatedTag': 'सुरक्षित बैठा हुआ मोड',
    'dtPrompt1': '50 से 3 घटाते हुए उलटी गिनती बोलें।',
    'dtPrompt2': 'अपने पसंदीदा 3 फलों के नाम बताएं।',
    'dtPrompt3': 'भारत के 3 शहरों के नाम बताएं।',
    'dashTitle': 'वेलनेस ट्रेंड और PDF',
    'tierBaselineSteady': 'बेसलाइन स्थिर',
    'tierWatchTrend': 'ट्रेंड पर नज़र रखें',
    'tierConsultSpecialist': 'विशेषज्ञ से मिलें',
    'dashBaselineVsToday': 'बेसलाइन बनाम आज',
    'dashFactorBreakdown': 'प्रमुख योगदान कारक',
    'dashLongitudinalTrends': 'समय के साथ ट्रेंड',
    'dashPersonalBaseline': 'व्यक्तिगत बेसलाइन',
    'dashRecentActivity': 'हालिया गतिविधि लॉग',
    'dashNoDataPrompt': 'अपना वेलनेस इंडेक्स देखने के लिए पहली जांच पूरी करें।',
    'dashNeedMoreForTrend': 'ट्रेंड लाइन देखने के लिए एक और जांच करें।',
    'dashDownloadPdf': 'डॉक्टर PDF डाउनलोड करें',
    'dashShareDoctor': 'डॉक्टर से साझा करें',
    'dashLinkCopied': 'शेयर लिंक कॉपी हो गया!',
    'dashPreviewDoctorView': 'डॉक्टर व्यू देखें',
    'chipGaitSpeed': 'चाल गति',
    'chipDualTaskCost': 'डुअल-टास्क लागत',
    'chipReactionTime': 'प्रतिक्रिया समय',
    'shareScreenTitle': 'क्लिनिशियन सारांश',
    'shareReadOnlyBadge': 'केवल पढ़ने योग्य',
    'shareExpiresLabel': 'समाप्ति',
    'shareDisclaimer': 'यह केवल वेलनेस ट्रैकिंग सारांश है — कोई चिकित्सकीय निदान नहीं। कृपया डॉक्टर से परामर्श लें।',
    'demoSwitcherTitle': 'डेमो प्रोफ़ाइल स्विचर',
    'demoSwitcherSubtitle': 'एक टैप में 30 दिनों का यथार्थवादी डेटा लोड करें।',
    'demoStableButton': '30-दिन स्थिर प्रोफ़ाइल लोड करें (रमेश, 68)',
    'demoDriftButton': '30-दिन ड्रिफ्ट प्रोफ़ाइल लोड करें (सुनीता, 72)',
    'caregiverSummaryTitle': 'देखभालकर्ता वेलनेस सारांश',
    'zeroPiiChip': 'कोई व्यक्तिगत जानकारी नहीं भेजी गई',
    'listenAloud': 'सुनें',
    'stopListening': 'रोकें',
    'refreshSummary': 'रिफ्रेश',
    'splashHeadline': 'हर दिन स्थिर चलने में आपका साथी',
    'splashSubcopy':
        'वरिष्ठ नागरिकों और परिवारों के लिए सरल दैनिक चाल और ध्यान जांच। सब कुछ आपके फ़ोन पर निजी रहता है।',
    'getStarted': 'शुरू करें',
    'splashHighlightWalk': '2-मिनट वॉक',
    'splashHighlightFamily': 'परिवार को शांति',
    'splashPrivacyFootnote': 'ऑन-डिवाइस गोपनीयता • कोई क्लाउड वीडियो नहीं',
    'onDeviceAiReady': 'ऑन-डिवाइस AI तैयार',
    'statCheckIns': 'चेक-इन',
    'statWeeklyStreak': 'साप्ताहिक क्रम',
    'statAvgSpeed': 'औसत गति',
    'wellnessIndexShort': 'वेलनेस इंडेक्स',
    'thisWeekLabel': 'इस सप्ताह',
    'daysUnit': 'दिन',
    'quickCheckInTitle': 'त्वरित चेक-इन',
    'navHome': 'होम',
    'navTrends': 'ट्रेंड',
    'navGames': 'गेम',
    'navSettings': 'सेटिंग्स',
    'shortWalkCheck': 'वॉक जांच',
    'shortCognitive': 'संज्ञानात्मक गेम',
    'shortDualTask': 'डुअल-टास्क',
    'shortTrendsPdf': 'ट्रेंड व PDF',
    'tabDualTask': 'डुअल-टास्क',
    'tabReaction': 'प्रतिक्रिया',
    'factorBreakdownShort': 'घटक विश्लेषण',
    'weightedIndexLabel': 'भारित इंडेक्स',
    'fullBodyInFrame': 'पूरा शरीर फ़्रेम में',
    'placePhoneGuide':
        'फ़ोन को स्थिर जगह पर 6 फ़ीट दूर सीधा रखें, फिर आराम से सामान्य गति से चलें।',
  };

  static const Map<String, String> _mr = {
    'appTitle': 'गतिमित्र',
    'wellnessSubtitle': 'प्रतिबंधात्मक आरोग्य साथी',
    'wellnessIndexTitle': 'गतीशीलता आणि संज्ञानात्मक वेलनेस इंडेक्स',
    'backendConnected': 'बॅकएंड कनेक्टेड (FastAPI + SQLite)',
    'backendOffline': 'बॅकएंड ऑफलाइन',
    'backendChecking': 'बॅकएंड तपासत आहे...',
    'retry': 'पुन्हा प्रयत्न करा',
    'back': 'मागे',
    'next': 'पुढे जा',
    'cancel': 'रद्द करा',
    'stepOf': 'टप्पा',
    'saving': 'कृपया थांबा...',
    'chooseLanguageTitle': 'तुमची भाषा निवडा',
    'chooseLanguageSubtitle': 'तुम्ही ही सेटिंग्जमध्ये कधीही बदलू शकता.',
    'consentTitle': 'तुमची गोपनीयता आणि संमती',
    'consentDisclosure':
        'कॅमेरा व्हिडिओ फक्त तुमच्या डिव्हाइसवर प्रोसेस केला जातो आणि कधीही जतन किंवा अपलोड केला जात नाही. फक्त संख्यात्मक वेलनेस गुण जतन केले जातात.',
    'consentDetails':
        'DPDP मार्गदर्शक तत्त्वांनुसार आम्ही फक्त तुमची मूलभूत माहिती, संख्यात्मक वेलनेस ट्रेंड आणि ही संमती वेळ जतन करतो. तुम्ही सेटिंग्जमधून तुमचा सर्व डेटा कधीही हटवू शकता.',
    'consentCheckboxLabel':
        'मला हे समजले आहे आणि मी फक्त संख्यात्मक वेलनेस गुण व संमती नोंद जतन करण्यास संमती देतो/देते.',
    'consentRequiredHint': 'पुढे जाण्यासाठी कृपया वरील चौकटीत खूण करा.',
    'consentAgreeAndContinue': 'संमत आहे आणि पुढे जा',
    'consentOfflineNote':
        'संमती या डिव्हाइसवर जतन केली आहे. बॅकएंड उपलब्ध होताच सिंक होईल.',
    'profileSetupTitle': 'तुमची प्रोफाइल तयार करा',
    'profileSetupSubtitle':
        'यामुळे तुमचा वेलनेस इंडेक्स बेसलाइन ट्रेंड अचूकपणे मांडण्यास मदत होते.',
    'fullNameLabel': 'पूर्ण नाव',
    'fullNameHint': 'उदा. आशा कुलकर्णी',
    'ageLabel': 'वय (वर्षे)',
    'ageHint': 'उदा. 68',
    'heightLabel': 'उंची (सेमी)',
    'heightHelper': 'पावलाची लांबी मोजण्यासाठी उपयुक्त',
    'roleLabel': 'गतिमित्र कोण वापरत आहे?',
    'roleSenior': 'ज्येष्ठ नागरिक',
    'roleCaregiver': 'काळजीवाहक',
    'saveAndStart': 'जतन करा आणि होमवर जा',
    'demoGuestButton': '1-टॅप डेमो गेस्ट',
    'demoGuestSubtitle': 'आशा कुलकर्णी, 68 वर्षे, 158 सेमी (त्वरित पाहण्यासाठी)',
    'orDivider': 'किंवा',
    'validationName': 'कृपया तुमचे पूर्ण नाव लिहा.',
    'validationAge': 'कृपया योग्य वय लिहा (18–110).',
    'validationHeight': 'कृपया सेमी मध्ये योग्य उंची लिहा (100–220).',
    'genericError': 'बॅकएंडशी संपर्क होऊ शकला नाही. कृपया पुन्हा प्रयत्न करा.',
    'greetingPrefix': 'नमस्कार',
    'homeIntro': 'तुमचा बेसलाइन ट्रेंड पाहण्यासाठी एक सोपी आरोग्य तपासणी निवडा.',
    'yearsOld': 'वर्षे',
    'cmUnit': 'सेमी',
    'cardGaitTitle': 'चाल तपासणी (Gait Walk)',
    'cardGaitSubtitle': 'ऑन-डिव्हाइस पोज़ किंवा मोशन सेन्सरने छोटी चाल तपासणी',
    'cardCognitiveTitle': 'संज्ञानात्मक मिनी-गेम्स',
    'cardCognitiveSubtitle': 'सोपे प्रतिसाद आणि स्मरणशक्ती तपासणी खेळ',
    'cardDualTaskTitle': 'डुअल-टास्क तपासणी',
    'cardDualTaskSubtitle': 'चालणे आणि विचार करण्याची एकत्रित आरोग्य तपासणी',
    'cardDashboardTitle': 'वेलनेस ट्रेंड आणि डॉक्टर PDF',
    'cardDashboardSubtitle': 'तुमचा बेसलाइन ट्रेंड पहा आणि डॉक्टरांशी शेअर करा',
    'settingsTooltip': 'सेटिंग्ज',
    'settingsTitle': 'सेटिंग्ज',
    'activeProfileTitle': 'सक्रिय प्रोफाइल',
    'languageSwitcherTitle': 'भाषा',
    'privacyTitle': 'गोपनीयता आणि DPDP नियंत्रण',
    'privacyBody':
        'कॅमेरा फ्रेम्स फक्त डिव्हाइस मेमरीमध्ये प्रोसेस करून लगेच काढून टाकल्या जातात. फक्त संख्यात्मक माहिती आणि संमती नोंदी जतन केल्या जातात.',
    'deleteDataButton': 'माझा सर्व डेटा हटवा',
    'deleteDataDescription':
        'तुमची प्रोफाइल, संमती नोंद, वेलनेस सेशन्स आणि शेअर लिंक्स कायमचे हटवा.',
    'deleteConfirmTitle': 'तुमचा सर्व डेटा हटवायचा का?',
    'deleteConfirmBody':
        'यामुळे तुमची प्रोफाइल, संमती नोंदी आणि वेलनेस गुण या डिव्हाइसवरून आणि सर्व्हरवरून कायमचे हटवले जातील.',
    'deleteConfirmAction': 'होय, सर्व हटवा',
    'comingSoonBadge': 'पुढील टप्प्यात उपलब्ध',
    'placeholderBody':
        'हा आरोग्य विभाग पुढील टप्प्यात जोडला जाईल. तुमची प्रोफाइल आणि भाषा निवड जतन केली आहे.',
    'backToHome': 'होमवर परत जा',
    'disclaimerFooter':
        'हे केवळ प्रतिबंधात्मक आरोग्य साधन आहे. तुमचा बेसलाइन ट्रेंड डॉक्टरांशी शेअर करा.',
    'gaitHubTitle': 'चाल आणि संतुलन तपासणी',
    'modeCameraTab': 'कॅमेरा वॉक',
    'modeImuTab': 'संतुलन स्वे',
    'privacyAiBadge': 'ऑन-डिव्हाइस AI • व्हिडिओ जतन नाही',
    'sampleStreamButton': 'सॅम्पल वॉक स्ट्रीमने टेस्ट करा',
    'sampleStreamActive': 'सॅम्पल वॉक चालू',
    'framingHint': 'मागे व्हा जेणेकरून डोक्यापासून घोट्यांपर्यंत दिसेल',
    'framingReady': 'तयार — संपूर्ण शरीर दिसत आहे',
    'startWalkCheck': '5 सेकंद वॉक तपासणी सुरू करा',
    'stopCheck': 'थांबवा',
    'getReadyLabel': 'तयार रहा',
    'walkNowLabel': 'आरामात चाला',
    'ttsWalkReady': 'पाच सेकंद आरामात चालण्यासाठी तयार व्हा.',
    'ttsWalkStart': 'आता चालायला सुरुवात करा.',
    'ttsWalkDone': 'छान! तुमची आरोग्य तपासणी पूर्ण झाली.',
    'cameraUnavailable': 'या डिव्हाइसवर कॅमेरा उपलब्ध नाही.',
    'useSampleStreamHint': 'तुम्ही वरील सॅम्पल वॉक स्ट्रीमने टेस्ट करू शकता.',
    'imuTitle': 'बसून / खिशात संतुलन तपासणी',
    'imuInstructions':
        '15 सेकंदांसाठी फोन कंबरेजवळ किंवा खिशात स्थिर ठेवून सुरक्षित बसा किंवा उभे रहा.',
    'startSwayCheck': '15 सेकंद संतुलन तपासणी सुरू करा',
    'sensorUnavailableNotice':
        'या डेस्कटॉप ब्राउझरमध्ये मोशन सेन्सर उपलब्ध नाहीत.',
    'simulateSensorButton': 'फोन सेन्सर टेस्ट सिम्युलेट करा',
    'steadyBaseline': 'स्थिर बेसलाइन',
    'mildVariation': 'थोडा फरक',
    'metricGaitSpeed': 'चाल वेग',
    'metricCadence': 'कॅडन्स',
    'metricSymmetry': 'पाऊल सममिती',
    'metricStrideCv': 'स्ट्राइड बदल',
    'metricStability': 'स्थिरता गुण',
    'metricSteps': 'मोजलेली पावले',
    'unitMps': 'मी/से',
    'unitSpm': 'पावले/मिनिट',
    'savedToLog': 'वेलनेस लॉगमध्ये जतन केले',
    'savingToLog': 'वेलनेस लॉगमध्ये जतन होत आहे...',
    'saveOfflineNotice': 'बॅकएंड ऑफलाइन — जतन करण्यासाठी पुन्हा प्रयत्न करा.',
    'runAgain': 'पुन्हा करा',
    'resultTitleWalk': 'वॉक तपासणी सारांश',
    'resultTitleSway': 'संतुलन स्वे सारांश',
    'sampleDataTag': 'सॅम्पल प्रीव्यू स्ट्रीम',
    'cogHubTitle': 'संज्ञानात्मक मिनी-गेम्स',
    'cogHubIntro': '2 मिनिटांची एकत्रित तपासणी निवडा किंवा कोणताही एक खेळ खेळा.',
    'cogCombinedTitle': '2-मिनिटे एकत्रित चेक-इन',
    'cogCombinedSubtitle': 'प्रतिसाद वेळ + अंक स्मरणशक्ती',
    'cogReactionTitle': 'प्रतिसाद वेळ',
    'cogReactionSubtitle': 'वर्तुळ हिरवे झाल्यावर 5 वेळा टॅप करा',
    'cogDigitTitle': 'अंक स्मरणशक्ती (Digit Span)',
    'cogDigitSubtitle': '3 ते 7 उच्चारलेले अंक ऐका आणि पुन्हा टाका',
    'rtWaitLabel': 'थांबा...',
    'rtTapNowLabel': 'आता टॅप करा!',
    'rtTooEarlyLabel': 'घाई झाली — हिरव्या रंगाची वाट पहा',
    'rtRoundLabel': 'फेरी',
    'rtStartButton': 'प्रतिसाद तपासणी सुरू करा',
    'rtInstruction': 'वर्तुळ हिरवे होण्याची वाट पहा आणि नंतर आरामात पटकन टॅप करा.',
    'dsInstruction': 'प्रत्येक अंक लक्षपूर्वक ऐका व पहा, नंतर त्याच क्रमाने टाका.',
    'dsWatchListen': 'पहा आणि ऐका...',
    'dsEnterDigits': 'अंक योग्य क्रमाने टाका',
    'dsSubmit': 'सबमिट करा',
    'dsClear': 'काढा',
    'dsAttemptLabel': 'प्रयत्न',
    'dsLengthLabel': 'अंक',
    'dsStartButton': 'स्मरणशक्ती तपासणी सुरू करा',
    'dsCorrectFeedback': 'छान!',
    'dsTryAgainFeedback': 'काही हरकत नाही — पुन्हा एकदा प्रयत्न करूया.',
    'cogResultTitle': 'संज्ञानात्मक तपासणी सारांश',
    'steadyFocus': 'स्थिर लक्ष',
    'metricMedianReaction': 'मध्यम प्रतिसाद',
    'metricDigitSpan': 'कमाल अंक क्रम',
    'metricAccuracy': 'अचूकता दर',
    'metricConsistency': 'सातत्य',
    'unitMs': 'मिसे',
    'unitDigits': 'अंक',
    'dtHubTitle': 'डुअल-टास्क तपासणी',
    'dtSafetyTitle': 'सुरक्षा तपासणी',
    'dtSafetyCheckFloor': '3–4 मीटर सपाट मोकळी जागा (कार्पेट/वायर्स नाहीत)',
    'dtSafetyCheckCaregiver': 'काळजीवाहक किंवा भक्कम आधार जवळ आहे',
    'dtStartWalking': 'वॉकिंग डुअल-टास्क सुरू करा (काळजीवाहक पुष्टी)',
    'dtSwitchSeated': 'बसून डुअल-टास्क निवडा (अतिसुरक्षित)',
    'dtBaselineTitle': 'टप्पा 1: सामान्य चाल बेसलाइन',
    'dtBaselineSubtitle': 'आम्ही तुमची सामान्य चाल आणि विचार करत चालण्याची तुलना करतो.',
    'dtUseTodayBaseline': 'आजची बेसलाइन चाल वापरा',
    'dtRunFreshBaseline': 'नवीन 5 सेकंद बेसलाइन चाल करा',
    'dtWalkStepTitle': 'टप्पा 2: चाला आणि विचार करत बोला',
    'dtSeatedStepTitle': 'बसून सुरक्षित डुअल-टास्क',
    'dtPromptLabel': 'बोलण्याचा प्रश्न',
    'dtCorrectBtn': 'बरोबर (+1)',
    'dtMissedBtn': 'चुकले / थांबले',
    'dtFinishBtn': 'पूर्ण करा व सारांश पहा',
    'dtStartSeatedBtn': 'बसून डुअल-टास्क सुरू करा',
    'dtResultTitle': 'डुअल-टास्क सारांश',
    'dtSingleSpeed': 'सामान्य चाल वेग',
    'dtDualSpeed': 'डुअल-टास्क वेग',
    'dtCostLabel': 'डुअल-टास्क भार',
    'dtCogAccuracy': 'संज्ञानात्मक अचूकता',
    'dtLowLoadPill': 'कमी संज्ञानात्मक-मोटर भार',
    'dtModerateLoadPill': 'मध्यम भार — ट्रेंड पहा',
    'dtSeatedTag': 'सुरक्षित बसलेला मोड',
    'dtPrompt1': '50 मधून 3 वजा करत उलटी मोजणी बोला.',
    'dtPrompt2': 'तुम्हाला आवडणारी 3 फळे सांगा.',
    'dtPrompt3': 'भारतातील 3 शहरांची नावे सांगा.',
    'dashTitle': 'वेलनेस ट्रेंड आणि PDF',
    'tierBaselineSteady': 'बेसलाइन स्थिर',
    'tierWatchTrend': 'ट्रेंड पहा',
    'tierConsultSpecialist': 'तज्ञांचा सल्ला घ्या',
    'dashBaselineVsToday': 'बेसलाइन आणि आज',
    'dashFactorBreakdown': 'प्रमुख घटक विश्लेषण',
    'dashLongitudinalTrends': 'कालानुसार ट्रेंड',
    'dashPersonalBaseline': 'वैयक्तिक बेसलाइन',
    'dashRecentActivity': 'अलीकडील नोंदी',
    'dashNoDataPrompt': 'तुमचा वेलनेस इंडेक्स पाहण्यासाठी पहिली तपासणी पूर्ण करा.',
    'dashNeedMoreForTrend': 'ट्रेंड लाइन पाहण्यासाठी आणखी एक तपासणी करा.',
    'dashDownloadPdf': 'डॉक्टर PDF डाउनलोड करा',
    'dashShareDoctor': 'डॉक्टरांशी शेअर करा',
    'dashLinkCopied': 'शेअर लिंक कॉपी झाली!',
    'dashPreviewDoctorView': 'डॉक्टर व्ह्यू पहा',
    'chipGaitSpeed': 'चाल वेग',
    'chipDualTaskCost': 'डुअल-टास्क भार',
    'chipReactionTime': 'प्रतिसाद वेळ',
    'shareScreenTitle': 'क्लिनिशियन सारांश',
    'shareReadOnlyBadge': 'फक्त वाचण्यासाठी',
    'shareExpiresLabel': 'मुदत',
    'shareDisclaimer': 'हा फक्त वेलनेस ट्रॅकिंग सारांश आहे — वैद्यकीय निदान नाही. कृपया डॉक्टरांशी चर्चा करा.',
    'demoSwitcherTitle': 'डेमो प्रोफाइल स्विचर',
    'demoSwitcherSubtitle': 'एका टॅपमध्ये 30 दिवसांचा डेटा लोड करा.',
    'demoStableButton': '30-दिवस स्थिर प्रोफाइल लोड करा (रमेश, 68)',
    'demoDriftButton': '30-दिवस ड्रिफ्ट प्रोफाइल लोड करा (सुनीता, 72)',
    'caregiverSummaryTitle': 'काळजीवाहक वेलनेस सारांश',
    'zeroPiiChip': 'कोणतीही वैयक्तिक माहिती पाठवली नाही',
    'listenAloud': 'ऐका',
    'stopListening': 'थांबवा',
    'refreshSummary': 'रिफ्रेश',
    'splashHeadline': 'दररोज स्थिर चालण्यात तुमचा सोबती',
    'splashSubcopy':
        'ज्येष्ठ नागरिक आणि कुटुंबीयांसाठी सोपी दैनंदिन चाल आणि लक्ष तपासणी. सर्व काही तुमच्या फोनवरच खाजगी राहते.',
    'getStarted': 'सुरू करा',
    'splashHighlightWalk': '2-मिनिट वॉक',
    'splashHighlightFamily': 'कुटुंबास शांतता',
    'splashPrivacyFootnote': 'ऑन-डिव्हाइस गोपनीयता • क्लाउड व्हिडिओ नाही',
    'onDeviceAiReady': 'ऑन-डिव्हाइस AI तयार',
    'statCheckIns': 'चेक-इन',
    'statWeeklyStreak': 'साप्ताहिक सातत्य',
    'statAvgSpeed': 'सरासरी वेग',
    'wellnessIndexShort': 'वेलनेस इंडेक्स',
    'thisWeekLabel': 'या आठवड्यात',
    'daysUnit': 'दिवस',
    'quickCheckInTitle': 'त्वरित चेक-इन',
    'navHome': 'होम',
    'navTrends': 'ट्रेंड',
    'navGames': 'खेळ',
    'navSettings': 'सेटिंग्ज',
    'shortWalkCheck': 'वॉक तपासणी',
    'shortCognitive': 'संज्ञानात्मक खेळ',
    'shortDualTask': 'डुअल-टास्क',
    'shortTrendsPdf': 'ट्रेंड व PDF',
    'tabDualTask': 'डुअल-टास्क',
    'tabReaction': 'प्रतिसाद',
    'factorBreakdownShort': 'घटक विश्लेषण',
    'weightedIndexLabel': 'भारित इंडेक्स',
    'fullBodyInFrame': 'संपूर्ण शरीर फ्रेममध्ये',
    'placePhoneGuide':
        'फोन स्थिर जागी 6 फूट दूर सरळ ठेवा आणि नंतर आरामात तुमच्या नैसर्गिक वेगाने चाला.',
  };
}
