/// Sub-collections stored under `users/{uid}/vehicles/{vehicleId}/`.
///
/// Permanent deletion (GAR-FR-09) removes every document of every
/// collection listed here before it removes the vehicle. Firestore clients
/// cannot discover sub-collections, so **each feature that stores data
/// under a vehicle must add its collection here** when it is implemented
/// (planned: `maintenance` F2, `reminders` F3, `fuel` F4, `expenses` F5,
/// `invoices` F6), together with its own rules in `firestore.rules`.
///
/// F1 stores no sub-collections, so the list is empty. Vehicle files are
/// removed separately (everything under the vehicle's storage folder).
const List<String> vehicleChildCollections = [];
