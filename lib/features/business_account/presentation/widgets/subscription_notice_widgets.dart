import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/contact_launcher.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/subscription_notice.dart';
import '../state/subscription_notice_holder.dart';
import '../utils/plan_upgrade_whatsapp.dart';

/// Textos del aviso de cobro, según la etapa.
extension SubscriptionNoticeText on SubscriptionNotice {
  String _day(DateTime? d) => d == null ? '' : AppFormatters.mediumDate(d);

  String _days(int n) => n == 1 ? '1 día' : '$n días';

  /// Una línea para la franja.
  String get title => switch (kind) {
    SubscriptionNoticeKind.trialEnding =>
      daysLeft == 0
          ? 'Tu prueba gratuita termina hoy'
          : 'Tu prueba gratuita termina en ${_days(daysLeft ?? 0)}',
    SubscriptionNoticeKind.trialPaused => 'Tu prueba gratuita terminó',
    SubscriptionNoticeKind.expiring =>
      daysLeft == 0
          ? 'Tu plan vence hoy'
          : 'Tu plan vence en ${_days(daysLeft ?? 0)}',
    SubscriptionNoticeKind.grace =>
      daysLeft == 0
          ? 'Tu plan venció: hoy es tu último día de gracia'
          : 'Tu plan venció: te quedan ${_days(daysLeft ?? 0)} de gracia',
    SubscriptionNoticeKind.paused =>
      'Tu cuenta está en pausa por falta de pago',
  };

  /// Qué hacer, en una línea, para la franja.
  String get hint => switch (kind) {
    SubscriptionNoticeKind.trialEnding =>
      'Compra un plan para que tu cuenta no se pause.',
    SubscriptionNoticeKind.trialPaused =>
      'Compra un plan para volver a crear reservas, cobros y ventas.',
    SubscriptionNoticeKind.expiring =>
      'Renuévalo para que tu cuenta no se pause.',
    SubscriptionNoticeKind.grace =>
      'Renueva antes de que termine la gracia y tu cuenta se pause.',
    SubscriptionNoticeKind.paused =>
      'Renueva para volver a crear reservas, cobros y ventas.',
  };

  /// Explicación completa del diálogo: qué pasa y cuándo.
  List<String> get explanation => switch (kind) {
    SubscriptionNoticeKind.trialEnding => [
      'Tu prueba gratuita termina el ${_day(endsAt)}.',
      'Al terminar, tu cuenta queda en pausa hasta que compres un plan.',
    ],
    SubscriptionNoticeKind.trialPaused => [
      'Tu prueba gratuita terminó el ${_day(endsAt)}.',
      'Tu cuenta está en pausa hasta que compres un plan.',
    ],
    SubscriptionNoticeKind.expiring => [
      'Tu plan $planName vence el ${_day(endsAt)}.',
      'Si no lo renuevas, tendrás ${SubscriptionNotice.warnDays} días de '
          'gracia${graceEndsAt == null ? '' : ' (hasta el ${_day(graceEndsAt)})'} '
          'para seguir operando con normalidad. Después tu cuenta queda en '
          'pausa.',
    ],
    SubscriptionNoticeKind.grace => [
      'Tu plan $planName venció el ${_day(endsAt)}.',
      'Sigues operando con normalidad hasta el ${_day(graceEndsAt)}. '
          'Después, si no lo renuevas, tu cuenta queda en pausa.',
    ],
    SubscriptionNoticeKind.paused => [
      'Tu plan $planName venció el ${_day(endsAt)} y ya pasaron los '
          '${SubscriptionNotice.warnDays} días de gracia.',
      'Tu cuenta está en pausa hasta que renueves.',
    ],
  };

  /// Qué se detiene mientras la cuenta está en pausa.
  static const pausedEffects = [
    'Solo podrás consultar tu información.',
    'No podrás crear reservas, cobros ni ventas.',
    'Tu link de reservas dejará de recibir jugadores.',
  ];

  String get renewLabel => isTrial ? 'Comprar un plan' : 'Renovar por WhatsApp';
}

Color _accent(SubscriptionNotice notice) =>
    notice.urgent ? AppColors.statusDue : AppColors.amber500;

/// Franja del panel con el aviso de cobro; ocupa el ancho disponible.
class SubscriptionNoticeBanner extends StatelessWidget {
  const SubscriptionNoticeBanner({super.key, required this.notice});

  final SubscriptionNotice notice;

  @override
  Widget build(BuildContext context) {
    final color = _accent(notice);
    return Material(
      color: color.withValues(alpha: 0.14),
      child: SafeArea(
        top: false,
        child: Container(
          key: const Key('subscription-banner'),
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: color.withValues(alpha: 0.5)),
            ),
          ),
          child: Row(
            children: [
              Icon(
                notice.isPaused
                    ? Icons.pause_circle_outline_rounded
                    : Icons.event_busy_outlined,
                size: 22,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.title,
                      style: AppTypography.bodySm.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      notice.hint,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('subscription-banner-detail'),
                onPressed: () => showSubscriptionNoticeDialog(
                  context,
                  notice,
                  businessName: SubscriptionNoticeScope.businessNameOf(context),
                ),
                child: const Text('Ver detalle'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Explica qué pasa con la suscripción y deja renovar por WhatsApp.
Future<void> showSubscriptionNoticeDialog(
  BuildContext context,
  SubscriptionNotice notice, {
  String? businessName,
  UrlOpener? opener,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _SubscriptionNoticeDialog(
      notice: notice,
      onRenew: () => openRenewalRequest(
        dialogContext,
        planName: notice.planName,
        isTrial: notice.isTrial,
        businessName: businessName,
        opener: opener,
      ),
      onAccount: () {
        Navigator.of(dialogContext).pop();
        context.go(AppRoutes.businessSettings);
      },
    ),
  );
}

class _SubscriptionNoticeDialog extends StatelessWidget {
  const _SubscriptionNoticeDialog({
    required this.notice,
    required this.onRenew,
    required this.onAccount,
  });

  final SubscriptionNotice notice;
  final VoidCallback onRenew;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    final color = _accent(notice);
    return AlertDialog(
      key: const Key('subscription-dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      title: Row(
        children: [
          Icon(
            notice.isPaused
                ? Icons.pause_circle_outline_rounded
                : Icons.event_busy_outlined,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(notice.title)),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final line in notice.explanation)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(line, style: AppTypography.bodyMd),
              ),
            const SizedBox(height: 4),
            Text(
              notice.isPaused
                  ? 'Mientras tu cuenta esté en pausa:'
                  : 'Cuando tu cuenta quede en pausa:',
              style: AppTypography.bodyMd.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final effect in SubscriptionNoticeText.pausedEffects)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(
                        Icons.remove_circle_outline,
                        size: 16,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(effect, style: AppTypography.bodyMd)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              notice.isTrial
                  ? 'Cuando compres un plan, tu cuenta se reactiva.'
                  : 'Cuando renueves, tu cuenta se reactiva.',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('subscription-dialog-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Entendido'),
        ),
        OutlinedButton(
          key: const Key('subscription-dialog-account'),
          onPressed: onAccount,
          child: const Text('Ver mi plan'),
        ),
        FilledButton.icon(
          key: const Key('subscription-dialog-renew'),
          onPressed: onRenew,
          icon: const Icon(Icons.chat_rounded, size: 18),
          label: Text(notice.renewLabel),
        ),
      ],
    );
  }
}

/// Muestra el diálogo del aviso una vez al día al abrir el panel y expone el
/// aviso a la franja ([SubscriptionNoticeScope]).
class SubscriptionNoticeHost extends StatefulWidget {
  const SubscriptionNoticeHost({
    super.key,
    required this.holder,
    required this.readLastShown,
    required this.writeLastShown,
    required this.child,
    this.now,
  });

  final SubscriptionNoticeHolder holder;

  /// Día (`aaaa-mm-dd`) en que se mostró por última vez; `null` si nunca.
  final Future<String?> Function() readLastShown;
  final Future<void> Function(String day) writeLastShown;
  final Widget child;

  /// Hoy (inyectable para pruebas).
  final DateTime Function()? now;

  @override
  State<SubscriptionNoticeHost> createState() => _SubscriptionNoticeHostState();
}

class _SubscriptionNoticeHostState extends State<SubscriptionNoticeHost> {
  var _checked = false;

  @override
  void initState() {
    super.initState();
    widget.holder.addListener(_maybeShow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  @override
  void dispose() {
    widget.holder.removeListener(_maybeShow);
    super.dispose();
  }

  String _today() {
    final d = (widget.now ?? DateTime.now)();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> _maybeShow() async {
    final notice = widget.holder.notice;
    if (notice == null || _checked || !mounted) return;
    _checked = true;
    String? last;
    try {
      last = await widget.readLastShown();
    } catch (_) {
      // Sin almacenamiento se muestra igual: mejor avisar de más que de menos.
    }
    if (!mounted) return;
    final today = _today();
    if (last == today) return;
    try {
      await widget.writeLastShown(today);
    } catch (_) {}
    if (!mounted) return;
    await showSubscriptionNoticeDialog(
      context,
      notice,
      businessName: widget.holder.businessName,
    );
  }

  @override
  Widget build(BuildContext context) =>
      SubscriptionNoticeScope(notifier: widget.holder, child: widget.child);
}
