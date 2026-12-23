/// The user's own settings, stored in the account document `users/{uid}`
/// (User entity, master PRD §11). Fails with a `DataException`.
abstract interface class UserSettingsRepository {
  /// The home electricity tariff in 1/10,000 ₪ per kWh (see `HomeTariff`),
  /// or `null` when the user has not set one (FUEL-FR-15, FR-039).
  Future<int?> fetchHomeTariff(String ownerId);

  /// Stores the tariff, or removes it with `null`. Completes only after the
  /// server confirmed it.
  Future<void> saveHomeTariff(String ownerId, int? tariff);
}
