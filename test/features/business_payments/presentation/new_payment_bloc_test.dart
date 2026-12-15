import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/domain/entities/sport.dart';
import 'package:mi_cancha/features/business_clients/domain/entities/client_filter.dart';
import 'package:mi_cancha/features/business_clients/domain/entities/client_profile.dart';
import 'package:mi_cancha/features/business_clients/domain/entities/customer_overview.dart';
import 'package:mi_cancha/features/business_clients/domain/entities/customer_query.dart';
import 'package:mi_cancha/features/business_clients/domain/entities/customers_page_result.dart';
import 'package:mi_cancha/features/business_clients/domain/usecases/get_business_customers.dart';
import 'package:mi_cancha/features/business_coupons/domain/entities/coupon.dart';
import 'package:mi_cancha/features/business_coupons/domain/usecases/coupon_usecases.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/new_payment.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment.dart';
import 'package:mi_cancha/features/business_payments/domain/usecases/create_payment.dart';
import 'package:mi_cancha/features/business_payments/presentation/bloc/new_payment/new_payment_bloc.dart';
import 'package:mi_cancha/features/business_reservations/domain/entities/customer.dart';
import 'package:mi_cancha/features/business_reservations/domain/entities/reservation.dart';
import 'package:mi_cancha/features/business_reservations/domain/entities/reservation_query.dart';
import 'package:mi_cancha/features/business_reservations/domain/usecases/booking_usecases.dart';
import 'package:mocktail/mocktail.dart';

class _MockCreatePayment extends Mock implements CreatePayment {}

class _MockGetCustomerCoupons extends Mock implements GetCustomerCoupons {}

class _MockGetReservation extends Mock implements GetReservation {}

class _MockGetCustomers extends Mock implements GetBusinessCustomers {}

class _MockListReservations extends Mock implements ListReservations {}

void main() {
  late _MockCreatePayment createPayment;
  late _MockGetCustomers getCustomers;
  late _MockListReservations listReservations;
  late _MockGetCustomerCoupons getCustomerCoupons;
  late _MockGetReservation getReservation;

  const sampleCustomer = Customer(
    id: 'cust-1',
    name: 'Carlos Ruiz',
    phone: '3001234567',
    documentId: '10102020',
  );

  final sampleReservation = Reservation(
    id: 'res-1',
    courtName: 'Cancha Sintética 1',
    sport: Sport.futbol,
    start: DateTime(2026, 10, 15, 18),
    end: DateTime(2026, 10, 15, 19),
    customerName: 'Carlos Ruiz',
    phone: '3001234567',
    totalPrice: 80000,
    amountPaid: 30000,
    status: ReservationStatus.confirmed,
    customer: sampleCustomer,
  );

  ClientProfile profile(String id, String name) => ClientProfile(
    id: id,
    name: name,
    phone: '3001234567',
    documentId: '10102020',
  );

  CustomersPageResult page(
    List<ClientProfile> items, {
    int page = 1,
    int total = 1,
  }) => CustomersPageResult(
    overview: const CustomerOverview(),
    items: items,
    total: total,
    page: page,
    pageSize: 20,
  );

  CustomerQuery query({int page = 1, String search = ''}) =>
      CustomerQuery(page: page, search: search, sort: ClientSortBy.recent);

  const newPayment = NewPayment(
    customerName: 'Carlos Ruiz',
    amount: 50000,
    method: PaymentMethod.efectivo,
    concept: PaymentConcept.saldo,
    customerId: 'cust-1',
    reservationId: 'res-1',
  );

  final paymentResult = Payment(
    id: 'pay-1',
    customerName: 'Carlos Ruiz',
    amount: 50000,
    method: PaymentMethod.efectivo,
    concept: PaymentConcept.saldo,
    status: PaymentStatus.approved,
    receivedAt: DateTime(2026, 10, 15, 12),
  );

  setUpAll(() {
    registerFallbackValue(newPayment);
    registerFallbackValue((query: const ReservationQuery(), page: 1));
    registerFallbackValue(const CustomerQuery());
  });

  setUp(() {
    createPayment = _MockCreatePayment();
    getCustomers = _MockGetCustomers();
    listReservations = _MockListReservations();
    getCustomerCoupons = _MockGetCustomerCoupons();
    getReservation = _MockGetReservation();
    when(() => getCustomerCoupons(any())).thenAnswer((_) async => const []);
  });

  NewPaymentBloc buildBloc() => NewPaymentBloc(
    createPayment: createPayment,
    getBusinessCustomers: getCustomers,
    listReservations: listReservations,
    getCustomerCoupons: getCustomerCoupons,
    getReservation: getReservation,
    searchDebounce: Duration.zero,
  );

  group('NewPaymentBloc', () {
    test('initial state has default values', () {
      final bloc = buildBloc();
      expect(bloc.state.status, NewPaymentStatus.initial);
      expect(bloc.state.targetMode, PaymentTargetMode.customer);
      expect(bloc.state.customerSearchStatus, EntitySearchStatus.idle);
      expect(bloc.state.customerResults, isEmpty);
      expect(bloc.state.selectedCustomer, isNull);
      expect(bloc.state.selectedReservation, isNull);
    });

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentStarted loads initial customers and reservations',
      setUp: () {
        when(
          () => getCustomers(any()),
        ).thenAnswer((_) async => page([profile('cust-1', 'Carlos Ruiz')]));
        when(() => listReservations(any())).thenAnswer(
          (_) async => ReservationPage(
            items: [sampleReservation],
            total: 1,
            page: 1,
            pageSize: 20,
          ),
        );
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentStarted()),
      expect: () => [
        const NewPaymentState(
          customerSearchStatus: EntitySearchStatus.loading,
          reservationSearchStatus: EntitySearchStatus.loading,
        ),
        NewPaymentState(
          customerResults: const [sampleCustomer],
          customerPage: 1,
          customerSearchStatus: EntitySearchStatus.ready,
          reservationResults: [sampleReservation],
          reservationSearchStatus: EntitySearchStatus.ready,
        ),
      ],
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentTargetModeChanged switches mode',
      build: buildBloc,
      act: (b) => b.add(
        const NewPaymentTargetModeChanged(PaymentTargetMode.reservation),
      ),
      expect: () => [
        const NewPaymentState(targetMode: PaymentTargetMode.reservation),
      ],
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentCustomerSearchChanged searches customers',
      setUp: () {
        when(
          () => getCustomers(query(search: 'Carlos')),
        ).thenAnswer((_) async => page([profile('cust-1', 'Carlos Ruiz')]));
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentCustomerSearchChanged('Carlos')),
      expect: () => [
        const NewPaymentState(customerSearchStatus: EntitySearchStatus.loading),
        const NewPaymentState(
          customerSearchStatus: EntitySearchStatus.ready,
          customerResults: [sampleCustomer],
          customerPage: 1,
        ),
      ],
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentCustomerSelected fetches customer reservations',
      setUp: () {
        when(() => listReservations(any())).thenAnswer(
          (_) async => ReservationPage(
            items: [sampleReservation],
            total: 1,
            page: 1,
            pageSize: 20,
          ),
        );
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentCustomerSelected(sampleCustomer)),
      verify: (b) {
        expect(b.state.selectedCustomer, sampleCustomer);
        expect(b.state.customerReservations, [sampleReservation]);
        expect(b.state.customerReservationsStatus, EntitySearchStatus.ready);
      },
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentReservationSelected links reservation and customer',
      build: buildBloc,
      act: (b) => b.add(NewPaymentReservationSelected(sampleReservation)),
      verify: (b) {
        expect(b.state.selectedReservation, sampleReservation);
        expect(b.state.selectedCustomer, sampleCustomer);
      },
    );

    group('cupones', () {
      const coupon = Coupon(
        id: 'c1',
        name: 'Fidelidad',
        requiredReservations: 10,
        rewardType: CouponRewardType.freeCourt,
        rewardDescription: 'Cancha gratis',
        redeemedCount: 0,
        state: CouponState.active,
        isActive: true,
      );
      const earned = CustomerCoupon(
        coupon: coupon,
        cardId: 'card-1',
        status: CouponCardStatus.earned,
        completed: 10,
        required: 10,
        stamps: [],
      );
      const inProgress = CustomerCoupon(
        coupon: coupon,
        cardId: 'card-2',
        status: CouponCardStatus.inProgress,
        completed: 3,
        required: 10,
        stamps: [],
      );

      Reservation withPaid(int paid) => Reservation(
        id: 'res-1',
        courtName: 'Cancha Sintética 1',
        sport: Sport.futbol,
        start: DateTime(2026, 10, 15, 18),
        end: DateTime(2026, 10, 15, 19),
        customerName: 'Carlos Ruiz',
        phone: '3001234567',
        totalPrice: 80000,
        amountPaid: paid,
        status: ReservationStatus.confirmed,
        customer: sampleCustomer,
      );

      void stubReservations() => when(() => listReservations(any())).thenAnswer(
        (_) async =>
            const ReservationPage(items: [], total: 0, page: 1, pageSize: 20),
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'al elegir cliente trae solo los bonos ganados',
        setUp: () {
          stubReservations();
          when(
            () => getCustomerCoupons('cust-1'),
          ).thenAnswer((_) async => const [earned, inProgress]);
        },
        build: buildBloc,
        act: (b) => b.add(const NewPaymentCustomerSelected(sampleCustomer)),
        verify: (b) {
          expect(b.state.earnedCoupons, [earned]);
          expect(b.state.couponsStatus, EntitySearchStatus.ready);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'al quitar el cliente se limpian sus bonos',
        setUp: () {
          stubReservations();
          when(
            () => getCustomerCoupons('cust-1'),
          ).thenAnswer((_) async => const [earned]);
        },
        build: buildBloc,
        act: (b) async {
          b.add(const NewPaymentCustomerSelected(sampleCustomer));
          await Future<void>.delayed(const Duration(milliseconds: 10));
          b.add(const NewPaymentCustomerSelected(null));
        },
        wait: const Duration(milliseconds: 10),
        verify: (b) {
          expect(b.state.earnedCoupons, isEmpty);
          expect(b.state.couponsStatus, EntitySearchStatus.idle);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'si fallan los bonos lo marca y permite cobrar igual',
        setUp: () {
          stubReservations();
          when(() => getCustomerCoupons('cust-1')).thenThrow(Exception('red'));
        },
        build: buildBloc,
        act: (b) => b.add(const NewPaymentCustomerSelected(sampleCustomer)),
        verify: (b) {
          expect(b.state.couponsStatus, EntitySearchStatus.failure);
          expect(b.state.isSubmitting, isFalse);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'tras redimir actualiza la reserva y sus listas',
        setUp: () => when(
          () => getReservation('res-1'),
        ).thenAnswer((_) async => withPaid(50000)),
        build: buildBloc,
        seed: () => NewPaymentState(
          selectedCustomer: sampleCustomer,
          selectedReservation: sampleReservation,
          customerReservations: [sampleReservation],
        ),
        act: (b) => b.add(const NewPaymentCouponApplied('res-1')),
        verify: (b) {
          expect(b.state.couponRefreshStatus, EntitySearchStatus.ready);
          expect(b.state.selectedReservation?.amountPaid, 50000);
          expect(b.state.customerReservations.single.amountPaid, 50000);
          verify(() => getCustomerCoupons('cust-1')).called(1);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'tras redimir quita de la lista la reserva ya saldada',
        setUp: () => when(
          () => getReservation('res-1'),
        ).thenAnswer((_) async => withPaid(80000)),
        build: buildBloc,
        seed: () => NewPaymentState(
          selectedReservation: sampleReservation,
          reservationResults: [sampleReservation],
        ),
        act: (b) => b.add(const NewPaymentCouponApplied('res-1')),
        verify: (b) {
          expect(b.state.reservationResults, isEmpty);
          expect(b.state.selectedReservation?.isFullyPaid, isTrue);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'si no llega el saldo nuevo suelta la reserva para no cobrar de más',
        setUp: () =>
            when(() => getReservation('res-1')).thenThrow(Exception('red')),
        build: buildBloc,
        seed: () => NewPaymentState(selectedReservation: sampleReservation),
        act: (b) => b.add(const NewPaymentCouponApplied('res-1')),
        verify: (b) {
          expect(b.state.couponRefreshStatus, EntitySearchStatus.failure);
          expect(b.state.selectedReservation, isNull);
        },
      );
    });

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentSubmitted emits success on successful createPayment',
      setUp: () {
        when(() => createPayment(any())).thenAnswer((_) async => paymentResult);
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentSubmitted(newPayment)),
      expect: () => [
        const NewPaymentState(status: NewPaymentStatus.submitting),
        NewPaymentState(
          status: NewPaymentStatus.success,
          created: paymentResult,
        ),
      ],
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentSubmitted guarda el motivo si la API rechaza el pago',
      setUp: () {
        when(() => createPayment(any())).thenThrow(
          const ApiException(
            ApiErrorKind.conflict,
            statusCode: 409,
            message: 'La reserva ya está pagada: no admite más pagos',
          ),
        );
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentSubmitted(newPayment)),
      expect: () => [
        const NewPaymentState(status: NewPaymentStatus.submitting),
        const NewPaymentState(
          status: NewPaymentStatus.failure,
          errorMessage: 'La reserva ya está pagada: no admite más pagos',
        ),
      ],
    );

    blocTest<NewPaymentBloc, NewPaymentState>(
      'NewPaymentSubmitted emits failure when createPayment throws',
      setUp: () {
        when(() => createPayment(any())).thenThrow(Exception('API error'));
      },
      build: buildBloc,
      act: (b) => b.add(const NewPaymentSubmitted(newPayment)),
      expect: () => [
        const NewPaymentState(status: NewPaymentStatus.submitting),
        const NewPaymentState(status: NewPaymentStatus.failure),
      ],
    );

    group('solo reservas con saldo pendiente', () {
      Reservation reservation(
        String id, {
        required int paid,
        ReservationStatus status = ReservationStatus.confirmed,
      }) => Reservation(
        id: id,
        courtName: 'Cancha 1',
        sport: Sport.futbol,
        start: DateTime(2026, 10, 15, 18),
        end: DateTime(2026, 10, 15, 19),
        customerName: 'Carlos Ruiz',
        phone: '3001234567',
        totalPrice: 60000,
        amountPaid: paid,
        status: status,
        customer: sampleCustomer,
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'del cliente quita las pagadas y las canceladas',
        setUp: () => when(() => listReservations(any())).thenAnswer(
          (_) async => ReservationPage(
            items: [
              reservation('debe', paid: 20000),
              reservation('pagada', paid: 60000),
              reservation(
                'cancelada',
                paid: 0,
                status: ReservationStatus.cancelled,
              ),
            ],
            total: 3,
            page: 1,
            pageSize: 20,
          ),
        ),
        build: buildBloc,
        act: (bloc) =>
            bloc.add(const NewPaymentCustomerSelected(sampleCustomer)),
        verify: (b) =>
            expect(b.state.customerReservations.map((r) => r.id), ['debe']),
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'si la primera página está toda pagada busca en la siguiente',
        setUp: () {
          when(() => listReservations(any())).thenAnswer((invocation) async {
            final params =
                invocation.positionalArguments.first as ListReservationsParams;
            return params.page == 1
                ? ReservationPage(
                    items: [reservation('pagada', paid: 60000)],
                    total: 2,
                    page: 1,
                    pageSize: 1,
                  )
                : ReservationPage(
                    items: [reservation('debe', paid: 0)],
                    total: 2,
                    page: 2,
                    pageSize: 1,
                  );
          });
        },
        build: buildBloc,
        act: (bloc) => bloc.add(const NewPaymentReservationSearchChanged('')),
        skip: 1,
        expect: () => [
          isA<NewPaymentState>().having(
            (s) => s.reservationResults.map((r) => r.id),
            'reservas',
            ['debe'],
          ),
        ],
      );
    });

    group('clientes con scroll infinito', () {
      final first = [for (var i = 0; i < 20; i++) profile('c$i', 'Cliente $i')];
      NewPaymentState loaded() => NewPaymentState(
        customerSearchStatus: EntitySearchStatus.ready,
        customerResults: [
          for (final c in first)
            Customer(
              id: c.id,
              name: c.name,
              phone: c.phone,
              documentId: c.documentId,
            ),
        ],
        customerPage: 1,
        customerHasMore: true,
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'agrega la página siguiente (sin repetidos) y sabe cuándo termina',
        setUp: () => when(() => getCustomers(query(page: 2))).thenAnswer(
          (_) async => page(
            [profile('c19', 'Cliente 19'), profile('c20', 'Cliente 20')],
            page: 2,
            total: 21,
          ),
        ),
        build: buildBloc,
        seed: loaded,
        act: (b) => b.add(const NewPaymentCustomersNextPage()),
        verify: (b) {
          expect(b.state.customerResults.length, 21);
          expect(b.state.customerResults.last.id, 'c20');
          expect(b.state.customerPage, 2);
          expect(b.state.customerHasMore, isFalse);
          expect(b.state.customerLoadMoreStatus, EntitySearchStatus.idle);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'varios pedidos seguidos cargan una sola página',
        setUp: () => when(() => getCustomers(any())).thenAnswer((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return page([profile('c20', 'Cliente 20')], page: 2, total: 60);
        }),
        build: buildBloc,
        seed: loaded,
        act: (b) => b
          ..add(const NewPaymentCustomersNextPage())
          ..add(const NewPaymentCustomersNextPage())
          ..add(const NewPaymentCustomersNextPage()),
        wait: const Duration(milliseconds: 60),
        verify: (_) => verify(() => getCustomers(any())).called(1),
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'si falla, conserva la lista y permite reintentar',
        setUp: () =>
            when(() => getCustomers(any())).thenThrow(Exception('red')),
        build: buildBloc,
        seed: loaded,
        act: (b) => b.add(const NewPaymentCustomersNextPage()),
        verify: (b) {
          expect(b.state.customerLoadMoreStatus, EntitySearchStatus.failure);
          expect(b.state.customerResults.length, 20);
        },
      );

      blocTest<NewPaymentBloc, NewPaymentState>(
        'una búsqueda nueva descarta la página que llega tarde',
        setUp: () {
          when(() => getCustomers(query(page: 2))).thenAnswer((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return page([profile('late', 'Tarde')], page: 2, total: 40);
          });
          when(
            () => getCustomers(query(search: 'zz')),
          ).thenAnswer((_) async => page([profile('z', 'Zoila')]));
        },
        build: buildBloc,
        seed: loaded,
        act: (b) async {
          b.add(const NewPaymentCustomersNextPage());
          await Future<void>.delayed(const Duration(milliseconds: 5));
          b.add(const NewPaymentCustomerSearchChanged('zz'));
        },
        wait: const Duration(milliseconds: 80),
        verify: (b) => expect(b.state.customerResults.map((c) => c.id), ['z']),
      );
    });
  });
}
