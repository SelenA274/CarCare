import 'package:flutter/material.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/dashboard/presentation/dashboard_empty_screen.dart';

/// Top-level navigation driven by authentication state (PRD Figure 4).
///
/// * Not signed in -> SCR-01. A visitor can only reach SCR-01 (PRD §4).
/// * Signed in -> SCR-02 empty state (US-01 AC-1).
///
/// The session persisted by Firebase Authentication is restored on start,
/// so a signed-in user goes straight to SCR-02.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.repository});

  final AuthRepository repository;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AuthUser?> _authState = widget.repository
      .authStateChanges();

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
        return user == null
            ? AuthScreen(repository: widget.repository)
            : const DashboardEmptyScreen();
      },
    );
  }
}
