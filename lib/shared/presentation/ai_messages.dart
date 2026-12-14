import '../../l10n/app_localizations.dart';
import '../ai/ai_service.dart';

/// Localized, user-facing text for AI failures, shared by every AI feature
/// (FR-026, NFR-12: clear message, no internal details).
extension AiMessages on AppLocalizations {
  String aiFailureMessage(AiFailure failure) => switch (failure) {
    AiFailure.network => aiErrorNetwork,
    AiFailure.timeout => aiErrorTimeout,
    AiFailure.unavailable => aiErrorUnavailable,
    AiFailure.quotaExceeded => aiErrorQuota,
    AiFailure.rateLimited => aiErrorRateLimited,
    AiFailure.blocked => aiErrorBlocked,
    AiFailure.invalidResponse => aiErrorInvalidResponse,
    AiFailure.notConfigured => aiErrorNotConfigured,
    AiFailure.unknown => errorUnknown,
  };
}
