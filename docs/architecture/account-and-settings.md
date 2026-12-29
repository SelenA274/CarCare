# Account and settings

Main PRD V1.2: FR-001 – FR-005, FR-032, US-01, US-11, SCR-01, SCR-13. These
requirements belong to the main PRD and have no separate feature PRD. The
original record of the sign-in work is [archive/phase1.md](../archive/phase1.md) (historical).

## 1. Requirement status (22/12/2026)

| Requirement | Status | Implementation |
|---|---|---|
| FR-001 Registration | ✅ | `auth_screen.dart`; errors next to the field; one account per email |
| FR-002 Sign-in | ✅ | One general message for a wrong password, an unknown and a disabled account |
| FR-003 Password reset | ✅ | `forgot_password_screen.dart`; the same confirmation for known and unknown emails. Expired links are handled by Firebase's hosted page |
| FR-004 Profile, display name, sign-out | ✅ | `account_settings_screen.dart` |
| FR-005 Account deletion | ✅ | `account_deletion.dart`; the device test passed on 22/12/2026 on an Android emulator with local Firebase emulators |
| FR-039 Home electricity tariff in SCR-13 | ✅ | `home_tariff_dialog.dart`; used by the charging form ([FUEL §3.2](../features/FUEL-fuel-and-charging.md#32-charging)) |

## 2. Settings screen (SCR-13)

Opened from My account in the bottom bar ([navigation.md](navigation.md)).

| Item | Behaviour |
|---|---|
| Email | Shown, not editable |
| Display name | Up to 50 characters; saved in Firebase Authentication |
| Language | Hebrew or English; saved on the device |
| Appearance | System, light or dark; saved on the device |
| Home electricity tariff | ₪ per kWh, more than 0 and up to 10, four decimals; can be changed or removed. Stored in the account (`homeTariffPerKwh` in `users/{uid}`). Saved charges keep their cost |
| Notifications | Shows the permission state and opens the system settings |
| Sign out | Asks for confirmation; cancels this account's notifications on the device |
| Delete account | Explains what is deleted and asks for the password |

## 3. Account deletion

Order:

1. Confirm the password. A wrong password deletes nothing. Then Find My
   Car stops for this session: no parking save, edit, removal or reminder
   starts, and one already running finishes first.
2. Delete `users/{uid}` (the AI consent and the home tariff).
3. Delete every vehicle, active or archived, with its records (also charges),
   reminders and files (Firestore and Supabase).
4. Delete the parking spot `users/{uid}/parking/current` (whichever spot
   is current), cancel its reminder and clear this device's reminder
   marker of the account ([FMC](../features/FMC-find-my-car.md)). It is
   not under a vehicle, so step 3 never removes it. Then cancel the
   scheduled notifications.
5. Delete the Firebase account.

Success is shown only after the last step. After a failure the account still
exists, part of the data may already be deleted, and repeating the deletion
finishes it. After a failure Find My Car works again for the session.

Step 2 needs the `delete` rule for `users/{uid}`, added to `firestore.rules` on
16/12/2026. Whether that version is deployed is not recorded.

## 4. Tests

| File | Covers |
|---|---|
| `test/features/auth/` | Validation, error messages, sign-in, reset and sign-out screens |
| `test/features/account/account_settings_test.dart` | Settings screen and account deletion |
| `test/features/find_my_car/parking_account_deletion_test.dart` | The parking spot, reminder and marker in account deletion: order, nothing recreated meanwhile, failures, vehicles never removing the spot |
| `test/app/auth_gate_test.dart` | Signed-in and signed-out navigation |
| `test/app/language_test.dart` | Language switching |
| `integration_test/auth_flow_test.dart` | Registration, sign-in and reset on the emulators |
| `integration_test/vehicles_flow_test.dart` | Includes account deletion end to end; passed on 22/12/2026 on an Android emulator with local Firebase emulators |

Current results: [README.md](../README.md#tests).

## 5. Known limitations

- Firebase's page for an expired reset link was shown in English although
  Hebrew was requested (checked 12/12/2026).
- There is no Google or Apple sign-in (FR-034, future).
- The email address and the password cannot be changed in the settings screen.
- The AI consent cannot be withdrawn in the settings screen. The PRDs do not
  require it.
