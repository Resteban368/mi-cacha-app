import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/session/active_cash_register.dart';
import 'package:mi_cancha/core/widgets/app_add_fab.dart';
import 'package:mi_cancha/core/session/business_modules.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/core/usecase/usecase.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_limit.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_limit_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_limit_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_limit_cubit.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_register.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_shift.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/sale.dart';
import 'package:mi_cancha/core/session/shift_identities.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_registers_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_registers_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/sales_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/sales_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/sales_page.dart';
import 'package:mi_cancha/features/business_sales/presentation/widgets/cash_receipt.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetSales extends Mock implements GetSales {}

class _MockVoidSale extends Mock implements VoidSale {}

class _MockCashStatus extends Mock implements GetCashStatus {}

class _MockOpenCash extends Mock implements OpenCash {}

class _MockCloseCash extends Mock implements CloseCash {}

class _MockCashHistory extends Mock implements GetCashHistory {}

class _MockAddExpense extends Mock implements AddCashExpense {}

class _MockAddMovement extends Mock implements AddCashMovement {}

class _MockCutCash extends Mock implements CutCash {}

class _MockGetSuppliers extends Mock implements GetSuppliers {}

class _MockSaveSupplier extends Mock implements SaveSupplier {}

class _MockRegisters extends Mock implements CashRegistersRepository {}

class _MockLimits extends Mock implements CashLimitRepository {}

CashRegistersCubit _registersCubit(
  CashRegistersRepository repository, [
  ActiveCashRegister? active,
  ShiftIdentities? identities,
]) => CashRegistersCubit(
  getRegisters: GetCashRegisters(repository),
  getCurrent: GetCashRegisterCurrent(repository),
  saveRegister: SaveCashRegister(repository),
  setRegisterActive: SetCashRegisterActive(repository),
  openShift: OpenCashShift(repository),
  closeShift: CloseCashShift(repository),
  getHistory: GetCashRegisterHistory(repository),
  addExpense: AddShiftExpense(repository),
  voidExpense: VoidShiftExpense(repository),
  addMovement: AddShiftMovement(repository),
  voidMovement: VoidShiftMovement(repository),
  activeRegister: active ?? ActiveCashRegister(),
  identities: identities,
);

CashShift _shift(String registerId, String name, String employee) => CashShift(
  id: 'sh-$registerId',
  sessionId: 'ses-$registerId',
  registerId: registerId,
  registerName: name,
  employeeName: employee,
  openingCash: 50000,
  openedAt: _now,
  expectedCash: 62000,
  collected: 12000,
  methods: const [
    CashMethodTotal(
      code: 'EFECTIVO',
      name: 'Efectivo',
      count: 2,
      amount: 12000,
    ),
  ],
);

const _postobon = Supplier(id: 'sup-1', name: 'Postobón');

CashSession _cash({int? counted}) => CashSession(
  id: 'cs-1',
  openingCash: 50000,
  openedAt: _now,
  openedByName: 'Esteban',
  expectedCash: 122500,
  closedAt: counted == null ? null : _now,
  countedCash: counted,
  difference: counted == null ? null : counted - 122500,
  methods: const [
    CashMethodTotal(
      code: 'EFECTIVO',
      name: 'Efectivo',
      count: 4,
      amount: 72500,
    ),
    CashMethodTotal(code: 'NEQUI', name: 'Nequi', count: 1, amount: 5000),
  ],
  collected: 77500,
);

final _now = DateTime.now();

Sale _sale(
  String id,
  int total, {
  String? reservationId,
  String? method,
  bool voided = false,
  String product = 'Agua 600 ml',
  String? customer,
  bool reservationPaid = false,
  int? reservationPending,
}) => Sale(
  id: id,
  reservationId: reservationId,
  customerName: customer,
  total: total,
  status: voided ? SaleStatus.voided : SaleStatus.active,
  voidReason: voided ? 'Reserva cancelada' : null,
  createdAt: _now,
  paymentMethod: method,
  courtName: reservationId == null ? null : 'Sintética 1',
  reservationStart: reservationId == null ? null : _now,
  reservationPaid: reservationPaid,
  reservationPending: reservationPending,
  items: [
    SaleItem(
      productName: product,
      unitPrice: total,
      quantity: 1,
      subtotal: total,
    ),
  ],
);

final _sales = [
  _sale('s1', 15000, method: 'EFECTIVO'),
  _sale('s2', 48000, method: 'EFECTIVO', product: 'Cerveza Poker'),
  _sale('s3', 5000, method: 'NEQUI'),
  _sale('s4', 15000, reservationId: 'r1', customer: 'Pedro Prueba'),
  _sale(
    's5',
    9500,
    reservationId: 'r1',
    customer: 'Pedro Prueba',
    method: 'EFECTIVO',
  ),
  _sale('s6', 7500, reservationId: 'r2', customer: 'Juan', voided: true),
];

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(DateTime(2026));
    registerFallbackValue(CashShiftCloseType.parcial);
    registerFallbackValue((documentId: '', pin: ''));
    registerFallbackValue((id: 's1', reason: 'x'));
    registerFallbackValue(const NoParams());
    registerFallbackValue((amount: 0, note: null as String?));
    registerFallbackValue((supplierId: '', amount: 0, method: '', concept: ''));
    registerFallbackValue((
      type: CashMovementType.retiro,
      amount: 0,
      reason: '',
    ));
    registerFallbackValue((
      id: null as String?,
      name: '',
      documentId: null as String?,
      phone: null as String?,
      notes: null as String?,
    ));
  });

  late _MockGetSales getSales;
  late _MockVoidSale voidSale;
  late _MockCashStatus cashStatus;
  late _MockOpenCash openCash;
  late _MockCloseCash closeCash;
  late _MockAddExpense addExpense;
  late _MockGetSuppliers getSuppliers;
  late _MockSaveSupplier saveSupplier;
  late _MockAddMovement addMovement;
  late _MockCutCash cutCash;
  late _MockRegisters registers;
  late ShiftIdentities shiftIdentities;

  setUp(() {
    shiftIdentities = ShiftIdentities();
    registers = _MockRegisters();
    when(() => registers.registers()).thenAnswer((_) async => const []);
    addMovement = _MockAddMovement();
    cutCash = _MockCutCash();
    addExpense = _MockAddExpense();
    getSuppliers = _MockGetSuppliers();
    saveSupplier = _MockSaveSupplier();
    when(() => getSuppliers(false)).thenAnswer((_) async => [_postobon]);
    getSales = _MockGetSales();
    voidSale = _MockVoidSale();
    cashStatus = _MockCashStatus();
    openCash = _MockOpenCash();
    closeCash = _MockCloseCash();
    when(
      () => cashStatus(any()),
    ).thenAnswer((_) async => CashStatus(session: _cash()));
    when(() => getSales(any())).thenAnswer((_) async => _sales);
  });

  test('arqueo, pestañas y filtros del estado', () {
    final state = SalesState(day: _now, load: SalesLoad.ready, sales: _sales);
    expect(state.total, 92500);
    expect(state.walkInTotal, 68000);
    expect(state.consumptionsTotal, 24500);
    expect(state.byMethod.first.key, 'EFECTIVO');
    expect(state.byMethod.first.value, 72500);
    expect(state.chargedToReservations, 15000);
    expect(state.voidedCount, 1);
    expect(state.countOf(SalesTab.walkIn), 3);
    expect(state.countOf(SalesTab.consumptions), 2);
    expect(
      state.copyWith(method: () => chargedToReservation).visible.single.id,
      's4',
    );
    expect(state.copyWith(query: 'poker').visible.single.id, 's2');
    expect(state.copyWith(query: 'pedro').visible, hasLength(2));
  });

  Future<SalesCubit> pump(
    WidgetTester tester,
    Size size, {
    CashLimit? limit,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = SalesCubit(getSales: getSales, voidSale: voidSale);
    await tester.pumpWidget(
      WriteAccessScope(
        notifier: WriteAccess()..update(canWrite: true),
        child: MaterialApp(
          home: Scaffold(
            body: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: cubit..load()),
                BlocProvider(
                  create: (_) => CashCubit(
                    getStatus: cashStatus,
                    openCash: openCash,
                    closeCash: closeCash,
                    getHistory: _MockCashHistory(),
                    addExpense: addExpense,
                    getSuppliers: getSuppliers,
                    saveSupplier: saveSupplier,
                    addMovement: addMovement,
                    cutCash: cutCash,
                  )..load(),
                ),
                BlocProvider(
                  create: (_) =>
                      _registersCubit(registers, null, shiftIdentities)..load(),
                ),
                if (limit != null)
                  BlocProvider(
                    create: (_) {
                      final repository = _MockLimits();
                      when(repository.get).thenAnswer((_) async => limit);
                      return CashLimitCubit(
                        getLimit: GetCashLimit(repository),
                        saveLimit: SaveCashLimit(repository),
                      )..load();
                    },
                  ),
              ],
              child: const SalesPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  for (final size in const [Size(390, 2400), Size(1440, 2000)]) {
    testWidgets('caja del día sin desbordes en ${size.width.toInt()} px', (
      tester,
    ) async {
      await pump(tester, size);
      expect(find.text('Ventas y caja de hoy'), findsOneWidget);
      expect(find.text('ARQUEO POR MÉTODOS'), findsOneWidget);
      expect(find.text('Anulaciones (1)'), findsOneWidget);
      expect(find.text('Por cobrar con la reserva'), findsOneWidget);
      expect(find.text('Cobrado · Nequi'), findsOneWidget);
      expect(find.text('Motivo: Reserva cancelada'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('consumo de una reserva ya pagada: se ve pagado', (tester) async {
    when(() => getSales(any())).thenAnswer(
      (_) async => [
        _sale('s4', 15000, reservationId: 'r1', reservationPaid: true),
        _sale('s7', 6000, reservationId: 'r3'),
      ],
    );
    final cubit = await pump(tester, const Size(1440, 2000));
    expect(find.text('Pagado con la reserva'), findsOneWidget);
    expect(find.text('Cargado a la reserva'), findsOneWidget);
    expect(find.text('Por cobrar con la reserva'), findsOneWidget);
    // Solo el consumo sin pagar queda por cobrar.
    expect(cubit.state.chargedToReservations, 6000);
  });

  testWidgets('lo pagado en la reserva cubre los consumos en orden', (
    tester,
  ) async {
    // Cancha 60.000 + cervezas 50.000 pagadas con 110.000; luego agua 7.000
    // (por cobrar) y gaseosas 10.000 con 4.000 abonados.
    when(() => getSales(any())).thenAnswer(
      (_) async => [
        _sale('s-agua', 7000, reservationId: 'r1', reservationPending: 7000),
        _sale(
          's-cerveza',
          50000,
          reservationId: 'r1',
          reservationPaid: true,
          reservationPending: 0,
        ),
        _sale(
          's-gaseosa',
          10000,
          reservationId: 'r2',
          reservationPending: 6000,
        ),
      ],
    );
    final cubit = await pump(tester, const Size(1440, 2000));
    expect(cubit.state.chargedToReservations, 13000);
    expect(find.text('Pagado con la reserva'), findsOneWidget);
    expect(find.text('Cargado a la reserva'), findsOneWidget);
    expect(find.text('Abonado con la reserva'), findsOneWidget);
    expect(find.text('Faltan \$6.000'), findsOneWidget);
    expect(find.text('\$13.000 por cobrar'), findsOneWidget);

    // Pestaña "Por cobrar": el agua y las gaseosas (parcial), no las cervezas.
    expect(cubit.state.countOf(SalesTab.pending), 2);
    await tester.tap(find.byKey(const Key('tab-pending')));
    await tester.pumpAndSettle();
    expect(find.text('Pagado con la reserva'), findsNothing);
    expect(find.text('Cargado a la reserva'), findsOneWidget);
    expect(find.text('Abonado con la reserva'), findsOneWidget);
  });

  group('tope de efectivo', () {
    testWidgets('sin tope en la pantalla no hay botón ni aviso', (
      tester,
    ) async {
      await pump(tester, const Size(1440, 2000));
      expect(find.byKey(const Key('cash-limit-config')), findsNothing);
      expect(find.byKey(const Key('cash-limit-warning')), findsNothing);
    });

    testWidgets('lejos del tope: el botón está y no hay aviso', (tester) async {
      await pump(
        tester,
        const Size(1440, 2000),
        limit: const CashLimit(limit: 1000000),
      );
      expect(find.byKey(const Key('cash-limit-config')), findsOneWidget);
      expect(find.byKey(const Key('cash-limit-warning')), findsNothing);
      expect(find.byKey(const Key('cash-limit-reached')), findsNothing);
    });

    testWidgets('cerca del tope recuerda hacer la recogida', (tester) async {
      // Efectivo esperado 122.500 de 130.000 = 94%.
      await pump(
        tester,
        const Size(1440, 2000),
        limit: const CashLimit(limit: 130000),
      );
      expect(find.byKey(const Key('cash-limit-warning')), findsOneWidget);
      expect(find.textContaining('(94%)'), findsOneWidget);
    });

    testWidgets('en el tope avisa y la recogida abre el retiro', (
      tester,
    ) async {
      await pump(
        tester,
        const Size(1440, 2000),
        limit: const CashLimit(limit: 120000),
      );
      expect(find.byKey(const Key('cash-limit-reached')), findsOneWidget);
      expect(find.textContaining('No se aceptan más cobros'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cash-limit-pickup')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('movement-amount')), findsOneWidget);
    });
  });

  testWidgets('cuadre de caja: muestra el faltante y cierra', (tester) async {
    when(
      () => closeCash(any()),
    ).thenAnswer((_) async => _cash(counted: 120000));
    await pump(tester, const Size(1440, 2000));
    expect(find.text('¿Listo para el cuadre de caja?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cash-close')));
    await tester.pumpAndSettle();
    expect(find.text(r'$122.500'), findsWidgets);
    await tester.enterText(find.byKey(const Key('cash-counted')), '120000');
    await tester.pump();
    expect(find.text(r'Faltante −$2.500'), findsOneWidget);

    when(
      () => cashStatus(any()),
    ).thenAnswer((_) async => CashStatus(lastClosed: _cash(counted: 120000)));
    await tester.tap(find.byKey(const Key('cash-close-confirm')));
    await tester.pumpAndSettle();

    verify(() => closeCash((amount: 120000, note: ''))).called(1);
    expect(find.text(r'Caja cerrada · Faltante −$2.500.'), findsOneWidget);
    expect(find.byKey(const Key('cash-open')), findsOneWidget);
  });

  testWidgets('pago a proveedor desde la caja abierta', (tester) async {
    when(() => addExpense(any())).thenAnswer(
      (_) async => CashExpense(
        id: 'ex-1',
        supplierName: 'Postobón',
        amount: 30000,
        method: 'EFECTIVO',
        concept: 'Bebidas',
        createdAt: _now,
      ),
    );
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-expense')));
    await tester.pumpAndSettle();
    // Un solo proveedor: queda elegido.
    expect(find.text('Postobón'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('expense-amount')), '30000');
    await tester.enterText(find.byKey(const Key('expense-concept')), 'Bebidas');
    await tester.tap(find.byKey(const Key('expense-save')));
    await tester.pumpAndSettle();

    verify(
      () => addExpense((
        supplierId: 'sup-1',
        amount: 30000,
        method: 'EFECTIVO',
        concept: 'Bebidas',
      )),
    ).called(1);
    expect(find.text('Pago a proveedor registrado.'), findsOneWidget);
  });

  testWidgets('registrar un proveedor sin salir del pago', (tester) async {
    when(() => getSuppliers(false)).thenAnswer((_) async => []);
    when(() => saveSupplier(any())).thenAnswer((_) async {
      when(() => getSuppliers(false)).thenAnswer(
        (_) async => [const Supplier(id: 'sup-9', name: 'Hielo Polar')],
      );
      return const Supplier(id: 'sup-9', name: 'Hielo Polar');
    });
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-expense')));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes proveedores registrados.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expense-new-supplier')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('supplier-name')),
      'Hielo Polar',
    );
    await tester.tap(find.byKey(const Key('supplier-save')));
    await tester.pumpAndSettle();

    expect(find.text('Hielo Polar'), findsOneWidget);
    expect(find.byKey(const Key('expense-supplier')), findsOneWidget);
  });

  testWidgets('el cuadre descuenta los pagos en efectivo', (tester) async {
    final withExpense = CashSession(
      id: 'cs-1',
      openingCash: 50000,
      openedAt: _now,
      expectedCash: 92500,
      methods: _cash().methods,
      collected: 77500,
      expenses: [
        CashExpense(
          id: 'ex-1',
          supplierName: 'Postobón',
          amount: 30000,
          method: 'EFECTIVO',
          concept: 'Bebidas',
          createdAt: _now,
        ),
      ],
      expensesTotal: 30000,
      cashExpensesTotal: 30000,
    );
    when(
      () => cashStatus(any()),
    ).thenAnswer((_) async => CashStatus(session: withExpense));
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-close')));
    await tester.pumpAndSettle();
    expect(find.text('Pagos a proveedores en efectivo'), findsOneWidget);
    expect(find.text(r'−$30.000'), findsWidgets);
    expect(find.text('Postobón · Bebidas'), findsOneWidget);
    expect(find.text(r'$92.500'), findsWidgets);
    await tester.enterText(find.byKey(const Key('cash-counted')), '92500');
    await tester.pump();
    expect(find.text('Cuadra'), findsOneWidget);
  });

  testWidgets('retiro de efectivo con motivo sugerido', (tester) async {
    when(() => addMovement(any())).thenAnswer(
      (_) async => CashMovement(
        id: 'mv-1',
        type: CashMovementType.retiro,
        amount: 100000,
        reason: 'Consignación al banco',
        createdAt: _now,
      ),
    );
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-movement')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('movement-amount')), '100000');
    await tester.tap(find.text('Consignación al banco'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('movement-save')));
    await tester.pumpAndSettle();

    verify(
      () => addMovement((
        type: CashMovementType.retiro,
        amount: 100000,
        reason: 'Consignación al banco',
      )),
    ).called(1);
    expect(find.text('Retiro registrado.'), findsOneWidget);
  });

  testWidgets('corte parcial: muestra la diferencia y la caja sigue abierta', (
    tester,
  ) async {
    when(() => cutCash(any())).thenAnswer(
      (_) async => CashCut(
        id: 'cut-1',
        expectedCash: 122500,
        countedCash: 120000,
        difference: -2500,
        createdAt: _now,
      ),
    );
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-cut')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cut-expected')), findsOneWidget);
    expect(find.byKey(const Key('cut-confirm')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cut-counted')), '120000');
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('cut-difference'))).data,
      startsWith('Faltante'),
    );
    await tester.tap(find.byKey(const Key('cut-confirm')));
    await tester.pumpAndSettle();

    verify(() => cutCash((amount: 120000, note: ''))).called(1);
    expect(find.textContaining('La caja sigue abierta'), findsOneWidget);
    expect(find.byKey(const Key('cash-cut')), findsOneWidget);
  });

  testWidgets('al cerrar muestra el comprobante y copia el resumen', (
    tester,
  ) async {
    final closed = CashSession(
      id: 'abcdef12-3456',
      openingCash: 50000,
      openedAt: _now,
      closedAt: _now,
      closedByName: 'Esteban',
      expectedCash: 122500,
      countedCash: 120000,
      difference: -2500,
      methods: _cash().methods,
      collected: 77500,
      businessName: 'El Golazo',
      movements: [
        CashMovement(
          id: 'mv-1',
          type: CashMovementType.retiro,
          amount: 30000,
          reason: 'Consignación',
          createdAt: _now,
        ),
      ],
      cashOutTotal: 30000,
    );
    when(() => closeCash(any())).thenAnswer((_) async => closed);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byKey(const Key('cash-close')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cash-counted')), '120000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('cash-close-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('COMPROBANTE DE CIERRE DE CAJA'), findsOneWidget);
    expect(find.text('El Golazo'), findsOneWidget);
    expect(find.text('FALTANTE'), findsOneWidget);
    expect(find.text('CC-ABCDEF12'), findsOneWidget);
    expect(find.text('Consignación'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('receipt-copy')));
    await tester.pump();
    expect(copied, contains('CIERRE DE CAJA · El Golazo'));
    expect(copied, contains(r'Retiros: −$30.000'));
    expect(copied, contains('FALTANTE'));
  });

  testWidgets('el comprobante cabe en un celular angosto', (tester) async {
    tester.view.physicalSize = const Size(340, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCashReceipt(context, _cash(counted: 122500)),
            child: const Text('ver'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ver'));
    await tester.pumpAndSettle();
    expect(find.text('CAJA CUADRADA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('abrir caja con la base', (tester) async {
    when(() => cashStatus(any())).thenAnswer((_) async => const CashStatus());
    when(() => openCash(any())).thenAnswer((_) async => _cash());
    await pump(tester, const Size(1440, 2000));
    expect(find.text('Caja cerrada'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cash-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cash-opening')), '50000');
    when(
      () => cashStatus(any()),
    ).thenAnswer((_) async => CashStatus(session: _cash()));
    await tester.tap(find.byKey(const Key('cash-open-confirm')));
    await tester.pumpAndSettle();

    verify(() => openCash((amount: 50000, note: ''))).called(1);
    expect(find.text('Caja abierta.'), findsOneWidget);
    expect(find.byKey(const Key('cash-close')), findsOneWidget);
  });

  testWidgets('con la caja cerrada no deja vender: ofrece abrirla', (
    tester,
  ) async {
    when(() => cashStatus(any())).thenAnswer((_) async => const CashStatus());
    await pump(tester, const Size(1440, 2000));

    await tester.tap(find.byType(AppAddFab));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cash-closed-dialog')), findsOneWidget);
    expect(find.text('La caja está cerrada'), findsOneWidget);

    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cash-closed-dialog')), findsNothing);
    expect(find.byKey(const Key('cash-opening')), findsNothing);

    await tester.tap(find.byType(AppAddFab));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cash-closed-open')));
    await tester.pumpAndSettle();
    // Sigue con la apertura de caja (base de efectivo).
    expect(find.byKey(const Key('cash-opening')), findsOneWidget);
  });

  testWidgets('sin el módulo de Ventas muestra el aviso', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BusinessModulesScope(
        notifier: BusinessModules(),
        child: MaterialApp(
          home: Scaffold(
            body: BlocProvider(
              create: (_) => SalesCubit(getSales: getSales, voidSale: voidSale),
              child: const SalesPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('sales-module-locked')), findsOneWidget);
    expect(
      find.text('El módulo de Ventas e inventario no está activo'),
      findsOneWidget,
    );
    verifyNever(() => getSales(any()));
  });

  testWidgets('pestaña de anuladas y anular desde el menú', (tester) async {
    when(() => voidSale(any())).thenAnswer(
      (_) async => _sale('s1', 15000, method: 'EFECTIVO', voided: true),
    );
    await pump(tester, const Size(1440, 2000));

    await tester.ensureVisible(find.byKey(const Key('tab-voided')));
    await tester.tap(find.byKey(const Key('tab-voided')));
    await tester.pumpAndSettle();
    expect(find.text('1 de 6'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('tab-all')));
    await tester.tap(find.byKey(const Key('tab-all')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sale-menu-s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('void-s1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('void-reason')), 'Error');
    await tester.pump();
    await tester.tap(find.byKey(const Key('void-confirm')));
    await tester.pumpAndSettle();

    verify(() => voidSale((id: 's1', reason: 'Error'))).called(1);
    expect(find.text('Venta anulada.'), findsOneWidget);
    expect(find.text('Anulaciones (2)'), findsOneWidget);
  });

  group('cajas con cajero', () {
    const caja1 = CashRegister(id: 'reg-1', name: 'Caja 1', open: true);
    const barra = CashRegister(id: 'reg-2', name: 'Barra');
    const terraza = CashRegister(id: 'reg-3', name: 'Terraza', open: true);

    void stubRegisters(Map<CashRegister, CashShift?> byRegister) {
      when(
        () => registers.registers(),
      ).thenAnswer((_) async => byRegister.keys.toList());
      for (final MapEntry(key: register, value: shift) in byRegister.entries) {
        when(() => registers.current(register.id)).thenAnswer(
          (_) async =>
              CashRegisterCurrent(register: register, activeShift: shift),
        );
      }
    }

    testWidgets('sin cajas, la caja clásica ofrece crear cajas y cajeros', (
      tester,
    ) async {
      await pump(tester, const Size(1440, 2000));
      expect(find.byKey(const Key('cash-banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('cash-more')));
      await tester.pumpAndSettle();
      expect(find.text('Cajeros'), findsOneWidget);
      expect(find.text('Crear cajas con cajero'), findsOneWidget);
    });

    for (final size in const [Size(390, 2400), Size(1440, 2000)]) {
      testWidgets(
        'pestañas en vez de la caja única en ${size.width.toInt()} px',
        (tester) async {
          stubRegisters({
            caja1: _shift('reg-1', 'Caja 1', 'Carlos'),
            barra: null,
          });
          await pump(tester, size);
          expect(find.byKey(const Key('cash-banner')), findsNothing);
          expect(find.byKey(const Key('registers-panel')), findsOneWidget);
          expect(find.byKey(const Key('register-tab-reg-1')), findsOneWidget);
          expect(find.byKey(const Key('register-tab-reg-2')), findsOneWidget);
          expect(
            find.byKey(const Key('register-shift-detail')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('register-handover')), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('abrir una caja pide la cédula y el PIN', (tester) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos'), barra: null});
      when(
        () => registers.openShift(
          registerId: 'reg-2',
          credentials: (documentId: '1234567', pin: '2468'),
          openingCash: 30000,
          note: '',
        ),
      ).thenAnswer((_) async => _shift('reg-2', 'Barra', 'Ana'));
      await pump(tester, const Size(1440, 2000));
      await tester.tap(find.byKey(const Key('register-tab-reg-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('register-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-dialog')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('pin-document')), '1234567');
      await tester.enterText(find.byKey(const Key('pin-code')), '2468');
      await tester.pump();
      await tester.tap(find.byKey(const Key('pin-confirm')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('register-opening')),
        '30000',
      );
      await tester.tap(find.byKey(const Key('register-open-confirm')));
      await tester.pumpAndSettle();
      verify(
        () => registers.openShift(
          registerId: 'reg-2',
          credentials: (documentId: '1234567', pin: '2468'),
          openingCash: 30000,
          note: '',
        ),
      ).called(1);
      expect(find.text('Barra abierta.'), findsOneWidget);
    });

    testWidgets('un PIN equivocado se muestra en el formulario', (
      tester,
    ) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos')});
      when(
        () => registers.closeShift(
          registerId: any(named: 'registerId'),
          credentials: any(named: 'credentials'),
          countedCash: any(named: 'countedCash'),
          closeType: any(named: 'closeType'),
          note: any(named: 'note'),
        ),
      ).thenThrow(
        const ApiException(
          ApiErrorKind.unauthorized,
          message: 'Cédula o PIN incorrectos',
        ),
      );
      await pump(tester, const Size(1440, 2000));
      await tester.tap(find.byKey(const Key('register-handover')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('pin-document')), '1234567');
      await tester.enterText(find.byKey(const Key('pin-code')), '0000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('pin-confirm')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('register-counted')),
        '61000',
      );
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('register-difference'))).data,
        startsWith('Faltante'),
      );
      await tester.tap(find.byKey(const Key('register-close-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Cédula o PIN incorrectos'), findsOneWidget);
    });

    testWidgets('sin cajas abiertas no deja vender', (tester) async {
      stubRegisters({const CashRegister(id: 'reg-2', name: 'Barra'): null});
      await pump(tester, const Size(1440, 2000));
      await tester.tap(find.byType(AppAddFab));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('registers-closed-dialog')), findsOneWidget);
    });

    testWidgets('con varias abiertas pregunta a cuál va el cobro', (
      tester,
    ) async {
      stubRegisters({
        barra: null,
        caja1: _shift('reg-1', 'Caja 1', 'Carlos'),
        terraza: _shift('reg-3', 'Terraza', 'Ana'),
      });
      await pump(tester, const Size(1440, 2000));
      // La pestaña elegida (Barra) está cerrada.
      await tester.tap(find.byKey(const Key('register-tab-reg-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppAddFab));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('registers-pick-dialog')), findsOneWidget);
      expect(find.byKey(const Key('registers-pick-reg-1')), findsOneWidget);
      expect(find.byKey(const Key('registers-pick-reg-3')), findsOneWidget);
    });

    testWidgets('identificado: los pagos no piden el PIN otra vez', (
      tester,
    ) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos')});
      shiftIdentities.remember('reg-1', (
        documentId: '1234567',
        pin: '2468',
      ), name: 'Carlos');
      await pump(tester, const Size(1440, 2000));
      expect(find.byKey(const Key('register-identity-clear')), findsOneWidget);
      expect(find.textContaining('Identificado: Carlos'), findsOneWidget);

      await tester.tap(find.byKey(const Key('register-movement')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('movement-actor-cashier')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-dialog')), findsNothing);
      expect(find.byKey(const Key('movement-type-INGRESO')), findsOneWidget);
    });

    testWidgets('sin identificar pide el PIN, y "Cambiar" lo vuelve a pedir', (
      tester,
    ) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos')});
      shiftIdentities.remember('reg-1', (
        documentId: '1234567',
        pin: '2468',
      ), name: 'Carlos');
      await pump(tester, const Size(1440, 2000));
      await tester.tap(find.byKey(const Key('register-identity-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register-identity-clear')), findsNothing);

      await tester.tap(find.byKey(const Key('register-movement')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('movement-actor-cashier')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-dialog')), findsOneWidget);
      expect(find.textContaining('Lo pedimos una vez'), findsOneWidget);
    });

    testWidgets('entregar el turno siempre pide el PIN', (tester) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos')});
      shiftIdentities.remember('reg-1', (
        documentId: '1234567',
        pin: '2468',
      ), name: 'Carlos');
      await pump(tester, const Size(1440, 2000));
      await tester.tap(find.byKey(const Key('register-handover')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-dialog')), findsOneWidget);
    });

    testWidgets('la caja de este equipo cerrada: avisa en vez de preguntar', (
      tester,
    ) async {
      stubRegisters({
        barra: null,
        caja1: _shift('reg-1', 'Caja 1', 'Carlos'),
        terraza: _shift('reg-3', 'Terraza', 'Ana'),
      });
      await pump(tester, const Size(1440, 2000));
      final cubit = tester
          .element(find.byKey(const Key('registers-panel')))
          .read<CashRegistersCubit>();
      await cubit.assignToDevice('reg-2');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register-device-reg-2')), findsOneWidget);

      await tester.tap(find.byType(AppAddFab));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('registers-device-closed-dialog')),
        findsOneWidget,
      );
      expect(find.text('Barra está cerrada'), findsOneWidget);
      expect(find.byKey(const Key('registers-pick-dialog')), findsNothing);
      // Puede cobrar en otra abierta.
      expect(find.byKey(const Key('registers-pick-reg-1')), findsOneWidget);
    });

    testWidgets('el botón de la franja asigna la caja a este equipo', (
      tester,
    ) async {
      stubRegisters({caja1: _shift('reg-1', 'Caja 1', 'Carlos')});
      await pump(tester, const Size(1440, 2000));
      expect(find.byKey(const Key('register-device-reg-1')), findsNothing);
      await tester.tap(find.byKey(const Key('register-device-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register-device-reg-1')), findsOneWidget);
      expect(
        find.textContaining('Este equipo cobra en Caja 1'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('register-device-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register-device-reg-1')), findsNothing);
    });
  });
}
