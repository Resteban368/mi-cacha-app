import 'package:equatable/equatable.dart';

import 'business_account.dart';

/// Etapa del cobro de la suscripción del negocio con Mi Cancha.
enum SubscriptionNoticeKind {
  /// La prueba gratuita termina en pocos días.
  trialEnding,

  /// La prueba terminó: cuenta en pausa hasta comprar un plan.
  trialPaused,

  /// El plan de pago vence en pocos días.
  expiring,

  /// El plan venció y opera en los días de gracia.
  grace,

  /// Venció y pasó la gracia: cuenta en pausa hasta renovar.
  paused,
}

/// Aviso de cobro que se le muestra al negocio; `null` si no hay nada que
/// avisar.
final class SubscriptionNotice extends Equatable {
  const SubscriptionNotice({
    required this.kind,
    required this.planName,
    this.daysLeft,
    this.endsAt,
    this.graceEndsAt,
  });

  /// Cuántos días antes del vencimiento (o fin de prueba) se empieza a avisar.
  static const warnDays = 3;

  final SubscriptionNoticeKind kind;
  final String planName;

  /// Días hasta el vencimiento (`expiring`, `trialEnding`) o hasta que termine
  /// la gracia (`grace`).
  final int? daysLeft;

  /// Cuándo vence el plan o termina la prueba.
  final DateTime? endsAt;

  /// Hasta cuándo opera en gracia (solo planes de pago).
  final DateTime? graceEndsAt;

  /// La cuenta ya está en pausa (solo consulta).
  bool get isPaused =>
      kind == SubscriptionNoticeKind.paused ||
      kind == SubscriptionNoticeKind.trialPaused;

  /// Es la prueba gratuita, no un plan de pago.
  bool get isTrial =>
      kind == SubscriptionNoticeKind.trialEnding ||
      kind == SubscriptionNoticeKind.trialPaused;

  /// Pide más atención: en pausa, en gracia o a un día o menos.
  bool get urgent =>
      isPaused ||
      kind == SubscriptionNoticeKind.grace ||
      (daysLeft ?? warnDays) <= 1;

  static SubscriptionNotice? from(Subscription plan, {DateTime? now}) {
    final today = now ?? DateTime.now();
    if (!plan.isPaidPlan) {
      if (plan.trialExpired) {
        return SubscriptionNotice(
          kind: SubscriptionNoticeKind.trialPaused,
          planName: plan.planName,
          endsAt: plan.nextPayment,
        );
      }
      final days = plan.trialDaysLeft;
      if (days != null && days <= warnDays) {
        return SubscriptionNotice(
          kind: SubscriptionNoticeKind.trialEnding,
          planName: plan.planName,
          daysLeft: days < 0 ? 0 : days,
          endsAt: plan.nextPayment,
        );
      }
      return null;
    }
    if (plan.planExpired) {
      return SubscriptionNotice(
        kind: SubscriptionNoticeKind.paused,
        planName: plan.planName,
        endsAt: plan.nextPayment,
        graceEndsAt: plan.graceEndsAt,
      );
    }
    if (plan.inGrace) {
      final end = plan.graceEndsAt;
      final left = end == null
          ? 0
          : (end.difference(today).inHours / 24).ceil().clamp(0, warnDays);
      return SubscriptionNotice(
        kind: SubscriptionNoticeKind.grace,
        planName: plan.planName,
        daysLeft: left,
        endsAt: plan.nextPayment,
        graceEndsAt: end,
      );
    }
    // Con cobro automático con tarjeta no hay nada que renovar a mano.
    if (plan.isExpiringSoon && !plan.autoBilling) {
      return SubscriptionNotice(
        kind: SubscriptionNoticeKind.expiring,
        planName: plan.planName,
        daysLeft: plan.planDaysLeft! < 0 ? 0 : plan.planDaysLeft,
        endsAt: plan.nextPayment,
        graceEndsAt: plan.graceEndsAt,
      );
    }
    return null;
  }

  @override
  List<Object?> get props => [kind, planName, daysLeft, endsAt, graceEndsAt];
}
