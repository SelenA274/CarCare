import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/firestore_error_mapper.dart';
import '../domain/user_settings_repository.dart';

/// [UserSettingsRepository] in the account document `users/{uid}`, which
/// also holds the AI consent. Each setting is written on its own, so saving
/// one never changes the other.
class FirestoreUserSettingsRepository implements UserSettingsRepository {
  FirestoreUserSettingsRepository({this._firestore});

  static const String homeTariffField = 'homeTariffPerKwh';

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _user(String ownerId) =>
      _db.collection('users').doc(ownerId);

  @override
  Future<int?> fetchHomeTariff(String ownerId) => _run('read', () async {
    final doc = await _user(ownerId)
        .get(const GetOptions(source: Source.server));
    final value = doc.data()?[homeTariffField];
    return value is num ? value.toInt() : null;
  });

  @override
  Future<void> saveHomeTariff(String ownerId, int? tariff) =>
      _run('save', () async {
        final ref = _user(ownerId);
        // Fails at once without a connection; a transaction is never queued
        // and saved later, after the user was told it failed.
        await ref.get(const GetOptions(source: Source.server));
        await _db.runTransaction((tx) async {
          final doc = await tx.get(ref);
          if (tariff != null) {
            tx.set(ref, {homeTariffField: tariff}, SetOptions(merge: true));
          } else if (doc.exists) {
            tx.update(ref, {homeTariffField: FieldValue.delete()});
          }
        }, timeout: serverConfirmationTimeout);
      });

  static Future<T> _run<T>(
    String operation,
    Future<T> Function() action,
  ) async {
    try {
      return await action().timeout(serverConfirmationTimeout);
    } on FirebaseException catch (e) {
      _log(operation, e.code);
      throw DataException(mapFirestoreErrorCode(e.code));
    } on TimeoutException {
      _log(operation, 'timeout');
      throw const DataException(DataFailure.network);
    } catch (e) {
      _log(operation, e.runtimeType.toString());
      throw const DataException(DataFailure.unknown);
    }
  }

  /// Never logs the value or the account (NFR-05).
  static void _log(String operation, String code) {
    if (kDebugMode) debugPrint('[CarCare][settings] $operation failed: $code');
  }
}
