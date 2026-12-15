import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/firestore_error_mapper.dart';
import '../application/account_deletion.dart';

/// [UserRecordStore] for `users/{uid}` in Cloud Firestore.
class FirestoreUserRecordStore implements UserRecordStore {
  FirestoreUserRecordStore({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<void> delete(String ownerId) async {
    final doc = _firestore.collection('users').doc(ownerId);
    try {
      final snapshot = await doc.get(const GetOptions(source: Source.server));
      if (!snapshot.exists) return;
      await doc.delete().timeout(serverConfirmationTimeout);
    } on FirebaseException catch (e) {
      throw DataException(mapFirestoreErrorCode(e.code));
    } on Exception {
      throw const DataException(DataFailure.network);
    }
  }
}
