import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/session/business_modules.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/purchase_order.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/inventory_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/purchase_order_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/inventory_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/purchase_order_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/purchase_orders_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/purchase_order_form_page.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/purchase_order_page.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/purchase_orders_page.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrders extends Mock implements PurchaseOrderRepository {}

class _MockInventory extends Mock implements InventoryRepository {}

class _MockCash extends Mock implements CashRepository {}

const _agua = Product(id: 'a', name: 'Agua', price: 2500, trackStock: true);
const _hielo = Product(id: 'h', name: 'Hielo', price: 3000, trackStock: true);
const _suppliers = [
  Supplier(id: 'sup-1', name: 'Distribuidora'),
  Supplier(id: 'sup-2', name: 'Hielera'),
];

PurchaseOrder _order({
  PurchaseOrderStatus status = PurchaseOrderStatus.pendiente,
  double received = 0,
}) => PurchaseOrder(
  id: 'o1',
  number: 7,
  status: status,
  supplierId: 'sup-1',
  supplierName: 'Distribuidora',
  createdAt: DateTime(2026, 12, 18),
  summary: PurchaseOrderSummary(
    lines: 1,
    orderedUnits: 10,
    receivedUnits: received,
    total: 20000,
    receivedValue: (received * 2000).round(),
  ),
  items: [
    PurchaseOrderItem(
      productId: 'a',
      productName: 'Agua',
      quantity: 10,
      unitCost: 2000,
      receivedQuantity: received,
    ),
  ],
);

void main() {
  late _MockOrders repository;
  late _MockInventory inventory;
  late _MockCash cash;

  setUpAll(() {
    registerFallbackValue(<ReceiveLine>[]);
    registerFallbackValue((
      supplierId: null,
      expectedAt: null,
      note: null,
      lines: <PurchaseOrderLine>[],
    ));
  });

  setUp(() {
    repository = _MockOrders();
    inventory = _MockInventory();
    cash = _MockCash();
    when(
      () => inventory.overview(),
    ).thenAnswer((_) async => const InventoryOverview(items: [_agua, _hielo]));
    when(
      () => cash.suppliers(includeInactive: any(named: 'includeInactive')),
    ).thenAnswer((_) async => _suppliers);
  });

  PurchaseOrderFormCubit buildForm() => PurchaseOrderFormCubit(
    getInventory: GetInventory(inventory),
    getSuppliers: GetSuppliers(cash),
    getOrder: GetPurchaseOrder(repository),
    getSuggestions: GetPurchaseSuggestions(repository),
    saveOrder: SavePurchaseOrder(repository),
  );

  PurchaseOrderCubit buildDetail() => PurchaseOrderCubit(
    getOrder: GetPurchaseOrder(repository),
    receiveOrder: ReceivePurchaseOrder(repository),
    cancelOrder: CancelPurchaseOrder(repository),
  );

  group('casos de uso', () {
    test('una orden necesita productos, cantidades y costos válidos', () async {
      final save = SavePurchaseOrder(repository);
      PurchaseOrderLine line(double q, int c) =>
          (productId: 'a', quantity: q, unitCost: c);
      PurchaseOrderLine other() => (productId: 'b', quantity: 1, unitCost: 1);
      SavePurchaseOrderParams params(List<PurchaseOrderLine> lines) => (
        id: null,
        supplierId: null,
        expectedAt: null,
        note: null,
        lines: lines,
      );

      expect(() => save(params(const [])), throwsArgumentError);
      expect(() => save(params([line(0, 100)])), throwsArgumentError);
      expect(() => save(params([line(1, -5)])), throwsArgumentError);
      expect(() => save(params([line(1, 5), line(2, 5)])), throwsArgumentError);

      // Con datos válidos llega al repositorio.
      when(() => repository.create(any())).thenAnswer((_) async => _order());
      await save(params([line(1, 5), other()]));
      verify(() => repository.create(any())).called(1);
    });

    test('con id edita; sin id crea', () async {
      when(() => repository.create(any())).thenAnswer((_) async => _order());
      when(
        () => repository.update(any(), any()),
      ).thenAnswer((_) async => _order());
      final save = SavePurchaseOrder(repository);
      const lines = [(productId: 'a', quantity: 2.0, unitCost: 100)];

      await save((
        id: null,
        supplierId: null,
        expectedAt: null,
        note: '  ',
        lines: lines,
      ));
      verify(() => repository.create(any())).called(1);

      await save((
        id: 'o1',
        supplierId: null,
        expectedAt: null,
        note: null,
        lines: lines,
      ));
      verify(() => repository.update('o1', any())).called(1);
    });

    test('recibir ignora lo que llegó en 0 y exige algo', () async {
      when(
        () => repository.receive(any(), any(), note: any(named: 'note')),
      ).thenAnswer((_) async => _order());
      final receive = ReceivePurchaseOrder(repository);

      expect(
        () => receive((
          id: 'o1',
          lines: const [(productId: 'a', quantity: 0.0, unitCost: null)],
          note: null,
        )),
        throwsArgumentError,
      );

      await receive((
        id: 'o1',
        lines: const [
          (productId: 'a', quantity: 6.0, unitCost: null),
          (productId: 'b', quantity: 0.0, unitCost: null),
        ],
        note: ' Factura 1 ',
      ));
      final lines =
          verify(
                () => repository.receive('o1', captureAny(), note: 'Factura 1'),
              ).captured.single
              as List<ReceiveLine>;
      expect(lines.map((l) => l.productId), ['a']);
    });
  });

  group('PurchaseOrderFormCubit', () {
    test('desde las sugerencias arranca con la cantidad sugerida', () async {
      when(() => repository.suggestions()).thenAnswer(
        (_) async => const [
          PurchaseSuggestion(
            productId: 'a',
            productName: 'Agua',
            stock: 2,
            minStock: 10,
            onOrder: 0,
            suggestedQuantity: 18,
            unitCost: 1500,
            supplierId: 'sup-1',
          ),
          PurchaseSuggestion(
            productId: 'h',
            productName: 'Hielo',
            stock: 0,
            minStock: 4,
            onOrder: 0,
            suggestedQuantity: 8,
            supplierId: 'sup-1',
          ),
        ],
      );
      final cubit = buildForm();
      await cubit.startNew(fromSuggestions: true);

      expect(cubit.state.load, PurchaseLoad.ready);
      expect(cubit.state.lines.map((l) => (l.productId, l.quantity)), [
        ('a', 18.0),
        ('h', 8.0),
      ]);
      // Mismo proveedor en todas: queda elegido.
      expect(cubit.state.supplierId, 'sup-1');
      expect(cubit.state.total, 18 * 1500);
    });

    test('con proveedores distintos no elige ninguno', () async {
      when(() => repository.suggestions()).thenAnswer(
        (_) async => const [
          PurchaseSuggestion(
            productId: 'a',
            productName: 'Agua',
            stock: 2,
            minStock: 10,
            onOrder: 0,
            suggestedQuantity: 18,
            supplierId: 'sup-1',
          ),
          PurchaseSuggestion(
            productId: 'h',
            productName: 'Hielo',
            stock: 0,
            minStock: 4,
            onOrder: 0,
            suggestedQuantity: 8,
            supplierId: 'sup-2',
          ),
        ],
      );
      final cubit = buildForm();
      await cubit.startNew(fromSuggestions: true);
      expect(cubit.state.supplierId, isNull);
    });

    test('agregar, editar, quitar y guardar la orden', () async {
      when(() => repository.create(any())).thenAnswer((_) async => _order());
      final cubit = buildForm();
      await cubit.startNew();

      cubit
        ..addProduct(_agua)
        ..addProduct(_agua) // repetido: se ignora
        ..addProduct(_hielo)
        ..setQuantity('a', 24)
        ..setUnitCost('a', 3200)
        ..removeLine('h')
        ..setSupplier('sup-1')
        ..setNote(' Para el sábado ');

      expect(cubit.state.lines, hasLength(1));
      expect(cubit.state.total, 76800);
      expect(cubit.state.canSave, isTrue);

      final result = await cubit.save();
      expect(result.error, isNull);
      expect(result.order?.number, 7);
      final draft =
          verify(() => repository.create(captureAny())).captured.single
              as PurchaseOrderDraft;
      expect(draft.supplierId, 'sup-1');
      expect(draft.note, 'Para el sábado');
      expect(draft.lines, [(productId: 'a', quantity: 24.0, unitCost: 3200)]);
    });

    test('editar carga las líneas y guarda con PUT', () async {
      when(() => repository.detail('o1')).thenAnswer((_) async => _order());
      when(
        () => repository.update(any(), any()),
      ).thenAnswer((_) async => _order());
      final cubit = buildForm();
      await cubit.startEditing('o1');

      expect(cubit.state.editingNumber, 7);
      expect(cubit.state.lines.single.unitCost, 2000);
      expect(cubit.state.supplierId, 'sup-1');

      await cubit.save();
      verify(() => repository.update('o1', any())).called(1);
      verifyNever(() => repository.create(any()));
    });

    test('un error de la API se devuelve para mostrarlo', () async {
      when(() => repository.create(any())).thenThrow(
        const ApiException(
          ApiErrorKind.notFound,
          message: 'Hay productos que no existen',
        ),
      );
      final cubit = buildForm();
      await cubit.startNew();
      cubit.addProduct(_agua);
      final result = await cubit.save();
      expect(result.error, 'Hay productos que no existen');
      expect(result.order, isNull);
      expect(cubit.state.saving, isFalse);
    });
  });

  group('PurchaseOrderCubit', () {
    test('recibir actualiza la orden y un 409 llega como mensaje', () async {
      when(() => repository.detail('o1')).thenAnswer((_) async => _order());
      final cubit = buildDetail();
      await cubit.load('o1');

      when(
        () => repository.receive(any(), any(), note: any(named: 'note')),
      ).thenAnswer(
        (_) async => _order(status: PurchaseOrderStatus.parcial, received: 4),
      );
      expect(
        await cubit.receive(const [
          (productId: 'a', quantity: 4.0, unitCost: null),
        ]),
        isNull,
      );
      expect(cubit.state.order!.status, PurchaseOrderStatus.parcial);
      expect(cubit.state.order!.items.single.pendingQuantity, 6);

      when(() => repository.cancel('o1')).thenThrow(
        const ApiException(
          ApiErrorKind.conflict,
          message: 'La orden ya está cerrada',
        ),
      );
      expect(await cubit.cancel(), 'La orden ya está cerrada');
    });
  });

  group('páginas', () {
    Future<void> pump<C extends StateStreamableSource<Object?>>(
      WidgetTester tester,
      Widget page,
      C cubit,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BusinessModulesScope(
          notifier: BusinessModules()..update(sales: true),
          child: WriteAccessScope(
            notifier: WriteAccess()..update(canWrite: true),
            child: MaterialApp(
              home: Scaffold(
                body: BlocProvider<C>.value(value: cubit, child: page),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('el listado muestra las órdenes y el atajo de sugerencias', (
      tester,
    ) async {
      when(
        () => repository.list(
          status: any(named: 'status'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer((_) async => (items: [_order()], total: 1));
      when(() => repository.suggestions()).thenAnswer(
        (_) async => const [
          PurchaseSuggestion(
            productId: 'a',
            productName: 'Agua',
            stock: 2,
            minStock: 10,
            onOrder: 0,
            suggestedQuantity: 18,
          ),
        ],
      );
      final cubit = PurchaseOrdersCubit(
        getOrders: GetPurchaseOrders(repository),
        getSuggestions: GetPurchaseSuggestions(repository),
      );
      await cubit.load();
      await pump(tester, const PurchaseOrdersPage(), cubit);

      expect(find.text('Orden #7 · Distribuidora'), findsOneWidget);
      expect(find.text('Pendiente'), findsWidgets);
      expect(find.byKey(const Key('po-suggested')), findsOneWidget);
      expect(find.text('Pedir lo que falta (1)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('po-filter-RECIBIDA')));
      await tester.pumpAndSettle();
      verify(
        () => repository.list(
          status: PurchaseOrderStatus.recibida,
          search: null,
          page: 1,
          pageSize: any(named: 'pageSize'),
        ),
      ).called(1);
    });

    testWidgets('recibir: propone lo pendiente y manda solo lo que cambió', (
      tester,
    ) async {
      when(() => repository.detail('o1')).thenAnswer((_) async => _order());
      when(
        () => repository.receive(any(), any(), note: any(named: 'note')),
      ).thenAnswer(
        (_) async => _order(status: PurchaseOrderStatus.parcial, received: 6),
      );
      final cubit = buildDetail();
      await cubit.load('o1');
      await pump(tester, const PurchaseOrderPage(), cubit);

      expect(find.text('Orden #7'), findsOneWidget);
      await tester.tap(find.byKey(const Key('po-receive')));
      await tester.pumpAndSettle();

      // Llegaron 6 de 10 y el proveedor cobró 2.400 en vez de 2.000.
      await tester.enterText(find.byKey(const Key('receive-qty-a')), '6');
      await tester.enterText(find.byKey(const Key('receive-cost-a')), '2400');
      await tester.enterText(
        find.byKey(const Key('receive-note')),
        'Factura 9',
      );
      await tester.tap(find.byKey(const Key('receive-confirm')));
      await tester.pumpAndSettle();

      final captured =
          verify(
                () => repository.receive('o1', captureAny(), note: 'Factura 9'),
              ).captured.single
              as List<ReceiveLine>;
      expect(captured, [(productId: 'a', quantity: 6.0, unitCost: 2400)]);
      expect(find.text('Parcial'), findsOneWidget);
    });

    testWidgets('recibir más de lo pendiente avisa y no llama a la API', (
      tester,
    ) async {
      when(() => repository.detail('o1')).thenAnswer((_) async => _order());
      final cubit = buildDetail();
      await cubit.load('o1');
      await pump(tester, const PurchaseOrderPage(), cubit);

      await tester.tap(find.byKey(const Key('po-receive')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('receive-qty-a')), '11');
      await tester.tap(find.byKey(const Key('receive-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('De Agua solo faltan 10.'), findsOneWidget);
      verifyNever(
        () => repository.receive(any(), any(), note: any(named: 'note')),
      );
    });

    testWidgets('una orden recibida ya no ofrece acciones', (tester) async {
      when(() => repository.detail('o1')).thenAnswer(
        (_) async => _order(status: PurchaseOrderStatus.recibida, received: 10),
      );
      final cubit = buildDetail();
      await cubit.load('o1');
      await pump(tester, const PurchaseOrderPage(), cubit);

      expect(find.byKey(const Key('po-receive')), findsNothing);
      expect(find.byKey(const Key('po-cancel')), findsNothing);
      expect(find.text('Recibido completo'), findsOneWidget);
    });

    testWidgets('el formulario suma el total y bloquea guardar sin líneas', (
      tester,
    ) async {
      final cubit = buildForm();
      await cubit.startNew();
      await pump(tester, const PurchaseOrderFormPage(backTo: '/'), cubit);

      FilledButton save() =>
          tester.widget<FilledButton>(find.byKey(const Key('po-save')));
      expect(save().onPressed, isNull);

      await tester.tap(find.byKey(const Key('po-add-product')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('po-pick-a')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('po-qty-a')), '24');
      await tester.enterText(find.byKey(const Key('po-cost-a')), '3200');
      await tester.pump();

      expect(find.byKey(const Key('po-total')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('po-total'))).data,
        r'$76.800',
      );
      expect(save().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('po-remove-a')));
      await tester.pumpAndSettle();
      expect(save().onPressed, isNull);
    });
  });
}
