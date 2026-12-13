import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/session/support_access.dart';

/// Entrada del «Entrar como negocio» del panel admin: recibe el token de
/// soporte en el enlace, abre la sesión del negocio sin pedir contraseña y
/// lleva al panel. Si el enlace no sirve o ya venció, va al login.
class SupportAccessPage extends StatefulWidget {
  const SupportAccessPage({
    super.key,
    required this.session,
    required this.token,
    this.name,
  });

  final SessionManager session;
  final String? token;
  final String? name;

  @override
  State<SupportAccessPage> createState() => _SupportAccessPageState();
}

class _SupportAccessPageState extends State<SupportAccessPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final token = widget.token;
    final access = SupportAccess.fromToken(token);
    final valid = access != null && access.expiresAt.isAfter(DateTime.now());
    if (valid) {
      // Sin refresh token: al vencer, la sesión se cierra sola.
      await widget.session.start(
        Session(
          accessToken: token!,
          role: Session.businessAdminRole,
          displayName: widget.name ?? '',
        ),
      );
    }
    if (!mounted) return;
    context.go(
      valid ? AppRoutes.businessReservations : AppRoutes.businessLogin,
    );
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
