/// The signed-in account, reduced to what the app needs.
class AuthUser {
  const AuthUser({required this.uid});

  /// Stable account identifier from the authentication provider.
  final String uid;
}

/// The profile details shown in account settings (FR-004, SCR-13).
class AccountProfile {
  const AccountProfile({this.email, this.displayName});

  final String? email;

  /// Empty or `null` when the user has not set one.
  final String? displayName;
}

/// Authentication operations required by Phase 1 (PRD FR-001 to FR-003).
///
/// This is the single place the rest of the app depends on for
/// authentication, so a provider change affects one implementation only
/// (PRD §14, "Repository/Service layer" mitigation).
///
abstract interface class AuthRepository {
  /// Emits the current account, or `null` when no one is signed in.
  /// Emits immediately on subscription with the persisted session state.
  Stream<AuthUser?> authStateChanges();

  /// Signs in an existing account (FR-002).
  ///
  /// Throws [AuthException] on failure.
  Future<void> signIn({required String email, required String password});

  /// Creates an account and signs it in (FR-001).
  ///
  /// Throws [AuthException] on failure.
  Future<void> register({required String email, required String password});

  /// Starts the password-reset flow for [email] (FR-003).
  ///
  /// Completes normally whether or not an account exists for [email], so
  /// callers can show a neutral confirmation (US-01 AC-4).
  /// [languageCode] selects the language of the reset email.
  ///
  /// Throws [AuthException] only for failures unrelated to account
  /// existence (for example, no network).
  Future<void> sendPasswordResetEmail({
    required String email,
    required String languageCode,
  });

  /// Ends the session on this device (FR-004).
  ///
  /// Only the local session is cleared: the account, its stored data and
  /// local app preferences (such as the appearance choice) are kept.
  /// [authStateChanges] then emits `null`, so the auth gate shows SCR-01.
  ///
  /// Throws [AuthException] if the session could not be ended.
  Future<void> signOut();

  /// The signed-in account's profile, or `null` when no one is signed in
  /// (FR-004).
  AccountProfile? currentProfile();

  /// Sets the display name of the signed-in account (FR-004).
  ///
  /// Throws [AuthException] on failure.
  Future<void> updateDisplayName(String displayName);

  /// Confirms the signed-in user's [password] before a sensitive action
  /// (account deletion, FR-005). A wrong password fails with
  /// [AuthFailure.invalidCredentials].
  ///
  /// Throws [AuthException] on failure.
  Future<void> reauthenticate({required String password});

  /// Deletes the signed-in account from the authentication provider
  /// (FR-005). The user's data must be deleted before. On success
  /// [authStateChanges] emits `null`.
  ///
  /// Throws [AuthException] on failure.
  Future<void> deleteAccount();
}
