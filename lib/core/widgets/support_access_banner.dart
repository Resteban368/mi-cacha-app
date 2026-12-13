import 'package:flutter/material.dart';

import '../session/session_manager.dart';
import '../session/support_access.dart';
import '../theme/app_colors.dart';

/// Franja fija arriba mientras la sesión es un acceso de soporte (el super
/// admin entrando como el negocio): avisa a quién se está viendo, cuándo
/// vence y deja salir.
class SupportAccessBanner extends StatelessWidget {
  const SupportAccessBanner({
    super.key,
    required this.session,
    required this.child,
  });

  final SessionManager session;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final access = SupportAccess.fromToken(session.accessToken);
      if (access == null) return child;
      final until = TimeOfDay.fromDateTime(access.expiresAt).format(context);
      final name = session.current?.displayName ?? '';
      return Column(
        children: [
          Material(
            color: AppColors.amber500,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.admin_panel_settings_rounded, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name.isEmpty
                            ? 'Acceso de soporte · vence a las $until'
                            : 'Acceso de soporte como $name · vence a las $until',
                        key: const Key('support-banner-text'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('support-banner-exit'),
                      onPressed: session.end,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.black,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Salir'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: child,
            ),
          ),
        ],
      );
    },
  );
}
