import 'package:equatable/equatable.dart';

/// Medios de pago usados en Colombia.
enum PaymentMethod {
  efectivo('EFECTIVO', requiresReference: false),
  breB('BRE_B', requiresReference: true),
  nequi('NEQUI', requiresReference: true),
  daviplata('DAVIPLATA', requiresReference: true),
  bancolombiaQr('BANCOLOMBIA_QR', requiresReference: true),
  transferencia('TRANSFERENCIA', requiresReference: true),

  /// Bono de un cupón: se muestra como pago, pero no es dinero (no suma al
  /// total ni se puede elegir al registrar un pago).
  cupon(null, requiresReference: false),

  /// Código del catálogo que la app aún no conoce (solo para mostrar).
  otro(null, requiresReference: false);

  const PaymentMethod(this.apiCode, {this.requiresReference = false});

  /// Código del catálogo de la API; `null` en [otro].
  final String? apiCode;

  /// Si este método de pago exige referencia bancaria / comprobante.
  final bool requiresReference;

  /// Medios que se pueden elegir al registrar un pago.
  static List<PaymentMethod> get selectable =>
      values.where((method) => method.apiCode != null).toList();

  static PaymentMethod fromApi(String code) =>
      values.firstWhere((method) => method.apiCode == code, orElse: () => otro);
}

/// A qué corresponde el pago dentro de la reserva (fijo en la plataforma).
enum PaymentConcept {
  anticipo('ANTICIPO'),
  saldo('SALDO'),
  total('TOTAL'),

  /// Pago de una venta suelta (agua, bebidas…) sin reserva.
  venta('VENTA');

  /// Conceptos que se eligen al registrar el pago de una reserva.
  static const selectable = [anticipo, saldo, total];

  const PaymentConcept(this.apiCode);

  /// Valor exacto que envía y recibe la API.
  final String apiCode;

  static PaymentConcept? fromApi(String? code) {
    if (code == null) return null;
    for (final concept in values) {
      if (concept.apiCode == code) return concept;
    }
    return null;
  }
}

/// Estado de validación del pago (fijo en la plataforma).
enum PaymentStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),

  /// Devuelto al cancelar la reserva.
  refunded('REFUNDED');

  /// Estados que se validan en la pantalla de Pagos (sin devoluciones).
  static const tabs = [pending, approved, rejected];

  const PaymentStatus(this.apiCode);

  /// Valor exacto que envía y recibe la API.
  final String apiCode;

  static PaymentStatus? fromApi(String? code) {
    if (code == null) return null;
    for (final status in values) {
      if (status.apiCode == code) return status;
    }
    return null;
  }
}

class Payment extends Equatable {
  const Payment({
    required this.id,
    required this.customerName,
    required this.amount,
    required this.method,
    required this.concept,
    required this.receivedAt,
    required this.status,
    this.number = 0,
    this.courtName,
    this.reservationStart,
    this.reference,
    this.note,
    this.rejectionReason,
    this.registeredByBusiness = false,
    int? courtAmount,
    this.productsAmount = 0,
    this.couponDetail,
    this.appliedBy,
    this.loyaltyStampCoupon,
  }) : courtAmount = courtAmount ?? amount - productsAmount;

  final String id;

  /// Consecutivo del pago dentro del negocio (Pago #12); 0 si no se conoce.
  final int number;
  final String customerName;

  /// Valor en pesos colombianos (COP), sin decimales.
  final int amount;
  final PaymentMethod method;
  final PaymentConcept concept;
  final DateTime receivedAt;
  final PaymentStatus status;

  /// Reserva asociada (si el pago viene de una reserva).
  final String? courtName;
  final DateTime? reservationStart;

  /// Referencia/número de transacción (transferencias y billeteras).
  final String? reference;
  final String? note;
  final String? rejectionReason;

  /// `true` si lo registró el negocio (p. ej. efectivo en taquilla);
  /// `false` si lo envió el jugador y requiere validación.
  final bool registeredByBusiness;

  /// Parte del pago que fue para la cancha y parte para productos (consumos
  /// o venta de mostrador). En una reserva, lo pagado cubre primero la
  /// cancha y luego los consumos. Suman [amount].
  final int courtAmount;
  final int productsAmount;

  /// Solo en un pago con cupón: `Fidelidad · 20% · Pago parcial`.
  final String? couponDetail;

  /// Solo en un pago con cupón: quien lo aplicó.
  final String? appliedBy;

  /// Nombre del cupón de fidelización al que este pago le sumó un sello (por
  /// dejar la reserva pagada por completo); `null` si no sumó ninguno.
  final String? loyaltyStampCoupon;

  /// Pago con cupón: no entró dinero.
  bool get isCoupon => method == PaymentMethod.cupon;

  /// Pago de una venta de mostrador (sin reserva).
  bool get isWalkInSale => concept == PaymentConcept.venta && courtName == null;

  /// Pago que cubrió cancha y consumos a la vez.
  bool get isSplit => courtAmount > 0 && productsAmount > 0;

  Payment copyWith({PaymentStatus? status, String? rejectionReason}) => Payment(
    id: id,
    customerName: customerName,
    amount: amount,
    method: method,
    concept: concept,
    receivedAt: receivedAt,
    status: status ?? this.status,
    courtName: courtName,
    reservationStart: reservationStart,
    reference: reference,
    note: note,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    registeredByBusiness: registeredByBusiness,
    courtAmount: courtAmount,
    productsAmount: productsAmount,
    couponDetail: couponDetail,
    appliedBy: appliedBy,
    loyaltyStampCoupon: loyaltyStampCoupon,
  );

  @override
  List<Object?> get props => [
    id,
    number,
    customerName,
    amount,
    method,
    concept,
    receivedAt,
    status,
    courtName,
    reservationStart,
    reference,
    note,
    rejectionReason,
    registeredByBusiness,
    courtAmount,
    productsAmount,
    couponDetail,
    appliedBy,
    loyaltyStampCoupon,
  ];
}
