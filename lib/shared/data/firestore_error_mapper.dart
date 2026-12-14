import 'data_failure.dart';

/// Maps a Cloud Firestore error code to a [DataFailure].
///
/// Pure function, so the mapping is unit-tested without Firebase.
/// Codes: https://firebase.google.com/docs/reference/kotlin/com/google/firebase/firestore/FirebaseFirestoreException.Code
DataFailure mapFirestoreErrorCode(String code) => switch (code) {
  'unavailable' || 'deadline-exceeded' => DataFailure.network,
  'permission-denied' || 'unauthenticated' => DataFailure.permissionDenied,
  'not-found' => DataFailure.notFound,
  _ => DataFailure.unknown,
};
