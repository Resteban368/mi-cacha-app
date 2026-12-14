import 'package:equatable/equatable.dart';

/// Administrador que inició sesión en el panel de negocio.
final class AdminProfile extends Equatable {
  const AdminProfile({
    required this.fullName,
    required this.email,
    required this.phone,
    required this.roleLabel,
    this.verified = false,
  });

  final String fullName;
  final String email;
  final String phone;

  /// Rol visible en el perfil (p. ej. "Admin Pro").
  final String roleLabel;
  final bool verified;

  /// `Carlos Rodríguez` → `CR`.
  String get initials => fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join();

  @override
  List<Object?> get props => [fullName, email, phone, roleLabel, verified];
}

/// Beneficio incluido en el plan.
final class PlanBenefit extends Equatable {
  const PlanBenefit({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  List<Object?> get props => [title, detail];
}

/// Suscripción del negocio a Mi Cancha.
final class Subscription extends Equatable {
  const Subscription({
    required this.planName,
    required this.monthlyPrice,
    required this.since,
    required this.nextPayment,
    required this.courtLimit,
    required this.courtsInUse,
    required this.benefits,
    this.salesModulePrice = 0,
    this.discountAmount = 0,
    this.isActive = true,
    this.autoBilling = true,
    this.nextPlanName,
    this.months,
    this.planDaysLeft,
    this.inGrace = false,
    this.graceEndsAt,
    this.planExpired = false,
    this.trialDaysLeft,
    this.trialExpired = false,
  });

  final String planName;

  /// Precio mensual en pesos colombianos.
  final int monthlyPrice;

  /// Lo que suma el módulo Ventas e inventario al mes; 0 si no se cobra.
  final int salesModulePrice;

  /// Descuento pactado al mes; 0 si no hay.
  final int discountAmount;
  final DateTime since;
  final DateTime nextPayment;
  final int courtLimit;
  final int courtsInUse;
  final List<PlanBenefit> benefits;
  final bool isActive;

  /// Cobro automático con tarjeta.
  final bool autoBilling;

  /// Plan al que puede cambiar: en prueba, «Mi Cancha». En un plan de pago
  /// suele ser `null` y no decide la acción (ver [isPaidPlan]).
  final String? nextPlanName;

  /// Meses de la última asignación o renovación; `null` en la prueba.
  final int? months;

  /// Días que le quedan al plan de pago; `null` en la prueba.
  final int? planDaysLeft;

  /// Venció pero sigue operando durante los días de gracia.
  final bool inGrace;

  /// Hasta cuándo opera en gracia.
  final DateTime? graceEndsAt;

  /// Venció y pasó la gracia: solo consulta hasta renovar.
  final bool planExpired;

  /// Días que le quedan a la prueba gratuita; `null` si no está en prueba.
  final int? trialDaysLeft;

  /// La prueba terminó: debe comprar un plan para seguir operando.
  final bool trialExpired;

  /// Duración de la prueba gratuita, en días.
  static const trialLength = 15;

  /// Está en prueba gratuita (vigente o vencida).
  bool get isTrial => trialDaysLeft != null;

  /// Día de la prueba en que va (1 a [trialLength]); `null` fuera de prueba.
  int? get trialDay => trialDaysLeft == null
      ? null
      : (trialLength - trialDaysLeft! + 1).clamp(1, trialLength);

  /// Un plan de pago que vence en 3 días o menos (todavía sin vencer).
  bool get isExpiringSoon =>
      !inGrace && !planExpired && planDaysLeft != null && planDaysLeft! <= 3;

  /// Plan de pago, a diferencia de la prueba (vigente o vencida), que no
  /// tiene costo.
  bool get isPaidPlan => monthlyPrice > 0;

  /// Total a pagar al mes: plan + módulos − descuento.
  int get totalMonthlyPrice => monthlyPrice + salesModulePrice - discountAmount;

  int get freeCourtSlots => (courtLimit - courtsInUse).clamp(0, courtLimit);

  /// Uso de canchas entre 0 y 1.
  double get usage =>
      courtLimit == 0 ? 0 : (courtsInUse / courtLimit).clamp(0, 1).toDouble();

  @override
  List<Object?> get props => [
    planName,
    monthlyPrice,
    salesModulePrice,
    discountAmount,
    since,
    nextPayment,
    courtLimit,
    courtsInUse,
    benefits,
    isActive,
    autoBilling,
    nextPlanName,
    months,
    planDaysLeft,
    inGrace,
    graceEndsAt,
    planExpired,
    trialDaysLeft,
    trialExpired,
  ];
}

/// Datos de la cuenta del administrador: perfil y suscripción.
/// Módulo de Ventas (productos, consumos, ventas sueltas y caja). Lo activa
/// el super admin desde el panel.
final class SalesModule extends Equatable {
  const SalesModule({this.enabled = false, this.enabledAt});

  final bool enabled;

  /// Desde cuándo está activo; `null` si nunca se activó.
  final DateTime? enabledAt;

  @override
  List<Object?> get props => [enabled, enabledAt];
}

final class BusinessAccount extends Equatable {
  const BusinessAccount({
    required this.admin,
    required this.subscription,
    this.salesModule = const SalesModule(),
  });

  final AdminProfile admin;

  /// `null` si el negocio aún no tiene plan.
  final Subscription? subscription;
  final SalesModule salesModule;

  @override
  List<Object?> get props => [admin, subscription, salesModule];
}
