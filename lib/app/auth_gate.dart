import 'dart:async';

import 'package:flutter/material.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/vehicles/application/garage_services.dart';

/// Top-level navigation driven by authentication state (PRD Figure 4).
///
/// * Not signed in -> SCR-01. A visitor can only reach SCR-01 (PRD §4).
/// * Signed in -> SCR-02 for that account (GAR-FR-04).
///
/// The session persisted by Firebase Authentication is restored on start,
/// so a signed-in user goes straight to SCR-02.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.repository,
    required this.garageServices,
  });

  final AuthRepository repository;
  final GarageServices garageServices;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AuthUser?> _authState = widget.repository
      .authStateChanges();

  bool _wasSignedIn = false;

  /// After sign-out (FR-004) or session loss, removes every screen pushed
  /// above the gate (dialogs, detail screens), so no signed-in screen stays
  /// reachable, e.g. with the back button.
  void _closeSignedInRoutes() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthUser?>(
      stream: _authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // An auth stream error is treated as signed out: the visitor sees
        // SCR-01 and never data (PRD §4).
        final user = snapshot.hasError ? null : snapshot.data;
        if (user == null && _wasSignedIn) {
          _closeSignedInRoutes();
          // No reminder notification of this account is shown after
          // sign-out (privacy, REM-FR-11).
          unawaited(widget.garageServices.notifications?.cancelAll());
        }
        _wasSignedIn = user != null;
        return user == null
            ? AuthScreen(repository: widget.repository)
            : DashboardScreen(
                // A new account never reuses the previous account's state.
                key: ValueKey(user.uid),
                authRepository: widget.repository,
                services: widget.garageServices,
                ownerId: user.uid,
              );
      },
    );
  }
}
