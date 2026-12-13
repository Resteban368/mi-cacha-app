import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/session/active_cash_register.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_register.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_shift.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/employee.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_registers_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/employees_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/inventory_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_registers_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/employees_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/inventory_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/inventory_reports_cubit.dart';
import 'package:mocktail/mocktail.dart';

class _MockRegisters extends Mock implements CashRegistersRepository {}

class _MockEmployees extends Mock implements EmployeesRepository {}

class _MockInventory extends Mock implements InventoryRepository {}

CashShift _shift(String registerId) => CashShift(
  id: 'sh-$registerId',
  sessionId: 's',
  registerId: registerId,
  registerName: registerId,
  employeeName: 'Carlos',
  openingCash: 0,
  openedAt: DateTime(2026, 12, 10, 8),
  expectedCash: 0,
);

void main() {
  setUpAll(() {
    registerFallbackValue((documentId: '', pin: ''));
    registerFallbackValue(DateTime(2026));
  });

  late _MockRegisters repository;
  late ActiveCashRegister active;

  CashRegistersCubit build() => CashRegistersCubit(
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
    activeRegister: active,
  );

  void stub(Map<CashRegister, CashRegisterCurrent?> byRegister) {
    when(
      () => repository.registers(),
    ).thenAnswer((_) async => byRegister.keys.toList());
    for (final MapEntry(:key, :value) in byRegister.entries) {
      if (value != null) {
        when(() => repository.current(key.id)).thenAnswer((_) async => value);
      }
    }
  }

  const caja1 = CashRegister(id: 'r1', name: 'Caja 1');
  const caja2 = CashRegister(id: 'r2', name: 'Caja 2', open: true);
  const vieja = CashRegister(id: 'r3', name: 'Vieja', isActive: false);

  setUp(() {
    repository = _MockRegisters();
    active = ActiveCashRegister();
  });

  group('CashRegistersCubit', () {
    test('sin cajas: el negocio sigue con la caja única', () async {
      stub({});
      final cubit = build();
      await cubit.load();
      expect(cubit.state.load, RegistersLoad.ready);
      expect(cubit.state.usesRegisters, isFalse);
      expect(active.id, isNull);
    });

    test('elige la caja con turno y los cobros van a ella', () async {
      stub({
        caja1: const CashRegisterCurrent(register: caja1),
        caja2: CashRegisterCurrent(register: caja2, activeShift: _shift('r2')),
        vieja: null,
      });
      final cubit = build();
      await cubit.load();
      expect(cubit.state.active.map((r) => r.id), ['r1', 'r2']);
      expect(cubit.state.selectedId, 'r2');
      expect(active.id, 'r2');
      verifyNever(() => repository.current('r3'));

      // Una pestaña cerrada: que la API decida (no se envía caja).
      cubit.select('r1');
      expect(active.id, isNull);
    });

    test('esperando relevo cuenta como abierta', () async {
      stub({
        caja2: const CashRegisterCurrent(
          register: caja2,
          waitingForPickup: true,
        ),
      });
      final cubit = build();
      await cubit.load();
      expect(cubit.state.open, hasLength(1));
      expect(active.id, 'r2');
    });

    test('valida cédula y PIN antes de llamar a la API', () async {
      stub({caja1: const CashRegisterCurrent(register: caja1)});
      final cubit = build();
      await cubit.load();
      expect(
        await cubit.openShift('r1', (documentId: '12', pin: '2468')),
        'Escribe la cédula del cajero (solo números).',
      );
      expect(
        await cubit.openShift('r1', (documentId: '1234567', pin: '12')),
        'El PIN tiene entre 4 y 6 dígitos.',
      );
      verifyNever(
        () => repository.openShift(
          registerId: any(named: 'registerId'),
          credentials: any(named: 'credentials'),
        ),
      );
    });

    test('al abrir recarga las cajas', () async {
      stub({caja1: const CashRegisterCurrent(register: caja1)});
      when(
        () => repository.openShift(
          registerId: 'r1',
          credentials: (documentId: '1234567', pin: '2468'),
          openingCash: 1000,
        ),
      ).thenAnswer((_) async => _shift('r1'));
      final cubit = build();
      await cubit.load();
      final error = await cubit.openShift('r1', (
        documentId: '1234567',
        pin: '2468',
      ), openingCash: 1000);
      expect(error, isNull);
      verify(() => repository.registers()).called(2);
    });
  });

  group('cajeros', () {
    late _MockEmployees employees;
    setUp(() => employees = _MockEmployees());

    test('nuevo: cédula y PIN válidos', () async {
      final save = SaveEmployee(employees);
      expect(
        () => save((id: null, name: 'Ana', documentId: '12a', pin: '2468')),
        throwsArgumentError,
      );
      expect(
        () => save((id: null, name: 'Ana', documentId: '1234567', pin: '12')),
        throwsArgumentError,
      );
      when(
        () => employees.create(name: 'Ana', documentId: '1234567', pin: '2468'),
      ).thenAnswer(
        (_) async =>
            const Employee(id: 'e', name: 'Ana', documentId: '1234567'),
      );
      await save((id: null, name: ' Ana ', documentId: '1234567', pin: '2468'));
    });

    test('editar sin PIN conserva el actual', () async {
      when(() => employees.update('e', name: 'Ana María')).thenAnswer(
        (_) async =>
            const Employee(id: 'e', name: 'Ana María', documentId: '1'),
      );
      await SaveEmployee(employees)((
        id: 'e',
        name: 'Ana María',
        documentId: '1',
        pin: '',
      ));
      verify(() => employees.update('e', name: 'Ana María')).called(1);
    });
  });

  group('variación del inventario', () {
    late _MockInventory inventory;
    setUp(() => inventory = _MockInventory());

    test('arranca en lo que va del mes y oculta lo que no se movió', () async {
      when(
        () => inventory.variation(
          from: DateTime(2026, 12),
          to: DateTime(2026, 12, 10),
        ),
      ).thenAnswer(
        (_) async => InventoryVariation(
          from: DateTime(2026, 12),
          to: DateTime(2026, 12, 10),
          items: const [
            InventoryVariationItem(
              productId: 'p1',
              productName: 'Agua',
              category: ProductCategory.agua,
              initialStock: 5,
              entries: 10,
              sales: 3,
              adjustments: 0,
              cancellations: 0,
              finalStock: 12,
            ),
            InventoryVariationItem(
              productId: 'p2',
              productName: 'Hielo',
              category: ProductCategory.agua,
              initialStock: 4,
              entries: 0,
              sales: 0,
              adjustments: 0,
              cancellations: 0,
              finalStock: 4,
            ),
          ],
        ),
      );
      final cubit = InventoryVariationCubit(
        getVariation: GetInventoryVariation(inventory),
        now: () => DateTime(2026, 12, 10, 18),
      );
      await cubit.load();
      expect(cubit.state.visible.single.productName, 'Agua');
      expect(cubit.state.products, hasLength(2));
      cubit.toggleOnlyMoved();
      expect(cubit.state.visible, hasLength(2));
    });

    test('rango al revés: error sin llamar a la API', () async {
      final cubit = InventoryVariationCubit(
        getVariation: GetInventoryVariation(inventory),
        now: () => DateTime(2026, 12, 10),
      );
      await cubit.setRange(DateTime(2026, 12, 5), DateTime(2026, 12, 1));
      expect(cubit.state.load, ReportLoad.failure);
      expect(cubit.state.error, 'La fecha final es anterior a la inicial.');
      verifyNever(
        () => inventory.variation(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );
    });
  });
}
