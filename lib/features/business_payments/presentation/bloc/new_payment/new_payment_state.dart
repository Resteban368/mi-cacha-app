part of 'new_payment_bloc.dart';

enum NewPaymentStatus { initial, submitting, success, failure }

enum EntitySearchStatus { idle, loading, ready, failure }

final class NewPaymentState extends Equatable {
  const NewPaymentState({
    this.status = NewPaymentStatus.initial,
    this.created,
    this.targetMode = PaymentTargetMode.customer,
    this.customerSearchStatus = EntitySearchStatus.idle,
    this.customerResults = const [],
    this.customerPage = 0,
    this.customerHasMore = false,
    this.customerLoadMoreStatus = EntitySearchStatus.idle,
    this.selectedCustomer,
    this.customerReservationsStatus = EntitySearchStatus.idle,
    this.customerReservations = const [],
    this.reservationSearchStatus = EntitySearchStatus.idle,
    this.reservationResults = const [],
    this.selectedReservation,
    this.couponsStatus = EntitySearchStatus.idle,
    this.earnedCoupons = const [],
    this.couponRefreshStatus = EntitySearchStatus.idle,
    this.errorMessage,
  });

  final NewPaymentStatus status;

  /// Motivo que dio la API al rechazar el pago (p. ej. «La reserva ya está
  /// pagada»); `null` si fue un fallo genérico.
  final String? errorMessage;
  final Payment? created;
  final PaymentTargetMode targetMode;

  final EntitySearchStatus customerSearchStatus;

  /// Clientes de todas las páginas cargadas (de 20 en 20).
  final List<Customer> customerResults;

  /// Última página de clientes cargada (0 = ninguna).
  final int customerPage;
  final bool customerHasMore;

  /// Carga de la página siguiente (scroll infinito).
  final EntitySearchStatus customerLoadMoreStatus;
  final Customer? selectedCustomer;

  final EntitySearchStatus customerReservationsStatus;
  final List<Reservation> customerReservations;

  final EntitySearchStatus reservationSearchStatus;
  final List<Reservation> reservationResults;
  final Reservation? selectedReservation;

  final EntitySearchStatus couponsStatus;

  /// Bonos del cliente listos para redimir.
  final List<CustomerCoupon> earnedCoupons;

  /// Actualización del saldo tras redimir; mientras carga no se puede cobrar,
  /// porque el monto en pantalla todavía no descuenta el cupón.
  final EntitySearchStatus couponRefreshStatus;

  bool get isSubmitting => status == NewPaymentStatus.submitting;

  bool get isRefreshingAfterCoupon =>
      couponRefreshStatus == EntitySearchStatus.loading;

  NewPaymentState copyWith({
    NewPaymentStatus? status,
    Payment? Function()? created,
    PaymentTargetMode? targetMode,
    EntitySearchStatus? customerSearchStatus,
    List<Customer>? customerResults,
    int? customerPage,
    bool? customerHasMore,
    EntitySearchStatus? customerLoadMoreStatus,
    Customer? Function()? selectedCustomer,
    EntitySearchStatus? customerReservationsStatus,
    List<Reservation>? customerReservations,
    EntitySearchStatus? reservationSearchStatus,
    List<Reservation>? reservationResults,
    Reservation? Function()? selectedReservation,
    EntitySearchStatus? couponsStatus,
    List<CustomerCoupon>? earnedCoupons,
    EntitySearchStatus? couponRefreshStatus,
    String? Function()? errorMessage,
  }) {
    return NewPaymentState(
      status: status ?? this.status,
      created: created != null ? created() : this.created,
      targetMode: targetMode ?? this.targetMode,
      customerSearchStatus: customerSearchStatus ?? this.customerSearchStatus,
      customerResults: customerResults ?? this.customerResults,
      customerPage: customerPage ?? this.customerPage,
      customerHasMore: customerHasMore ?? this.customerHasMore,
      customerLoadMoreStatus:
          customerLoadMoreStatus ?? this.customerLoadMoreStatus,
      selectedCustomer: selectedCustomer != null
          ? selectedCustomer()
          : this.selectedCustomer,
      customerReservationsStatus:
          customerReservationsStatus ?? this.customerReservationsStatus,
      customerReservations: customerReservations ?? this.customerReservations,
      reservationSearchStatus:
          reservationSearchStatus ?? this.reservationSearchStatus,
      reservationResults: reservationResults ?? this.reservationResults,
      selectedReservation: selectedReservation != null
          ? selectedReservation()
          : this.selectedReservation,
      couponsStatus: couponsStatus ?? this.couponsStatus,
      earnedCoupons: earnedCoupons ?? this.earnedCoupons,
      couponRefreshStatus: couponRefreshStatus ?? this.couponRefreshStatus,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    created,
    targetMode,
    customerSearchStatus,
    customerResults,
    customerPage,
    customerHasMore,
    customerLoadMoreStatus,
    selectedCustomer,
    customerReservationsStatus,
    customerReservations,
    reservationSearchStatus,
    reservationResults,
    selectedReservation,
    couponsStatus,
    earnedCoupons,
    couponRefreshStatus,
    errorMessage,
  ];
}
