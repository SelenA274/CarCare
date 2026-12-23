/// Sub-collections stored under `users/{uid}/vehicles/{vehicleId}/`.
///
/// Permanent deletion (GAR-FR-09) removes every document of every
/// collection listed here before it removes the vehicle. Firestore clients
/// cannot discover sub-collections, so **each feature that stores data
/// under a vehicle must add its collection here** when it is implemented,
/// together with its own rules in `firestore.rules`.
///
/// Vehicle files (including maintenance attachments) are removed
/// separately: everything under the vehicle's storage folder.
const List<String> vehicleChildCollections = [
  'maintenance', // Maintenance Log
  'reminders', // next-service reminders accepted after a periodic service
  'fuel', // Fuel & Charging Log: refuels
  'charging', // Fuel & Charging Log: charges
  'expenses', // Expenses
  'invoices', // Invoice Scanning (the files are in the vehicle's folder)
];
