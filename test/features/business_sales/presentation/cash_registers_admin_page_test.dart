import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/session/active_cash_register.dart';
import 'package:mi_cancha/core/session/business_modules.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_register.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_shift.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/employee.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_registers_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/employees_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_registers_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/employees_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/employees_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/cash_registers_admin_page.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/employees_page.dart';
import 'package:mocktail/mocktail.dart';

class _MockRegisters extends Mock implements CashRegistersRepository {}

class _MockEmployees extends Mock implements EmployeesRepository {}

const _caja1 = CashRegister(id: 'r1', name: 'Caja 1', open: true);
const _barra = CashRegister(id: 'r2', name: 'Barra');
const _vieja = CashRegister(id: 'r3', name: 'Vieja', isActive: false);

const _carlos = Employee(id: 'e1', name: 'Carlos', documentId: '1234567');
const _ana = Employee(
  id: 'e2',
  name: 'Ana',
  documentId: '7654321',
  isActive: false,
);

CashShift _shift() => CashShift(
  id: 'sh',
  sessionId: 's',
  registerId: 'r1',
  registerName: 'Caja 1',
  employeeName: 'Carlos',
  openingCash: 0,
  openedAt: DateTime(2026, 12, 13, 8),
  expectedCash: 0,
);

void main() {
  late _MockRegisters registers;
  late _MockEmployees employees;

  setUpAll(() => registerFallbackValue(const CashRegister(id: '', name: '')));

  setUp(() {
    registers = _MockRegisters();
    employees = _MockEmployees();
    when(
      () => registers.registers(),
    ).thenAnswer((_) async => [_caja1, _barra, _vieja]);
    when(() => registers.current('r1')).thenAnswer(
      (_) async => CashRegisterCurrent(register: _caja1, activeShift: _shift()),
    );
    when(
      () => registers.current('r2'),
    ).thenAnswer((_) async => const CashRegisterCurrent(register: _barra));
    when(() => employees.employees()).thenAnswer((_) async => [_carlos, _ana]);
  });

  Future<void> pump(
    WidgetTester tester, {
    int tab = 0,
    Size size = const Size(1280, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BusinessModulesScope(
        notifier: BusinessModules()..update(sales: true),
        child: WriteAccessScope(
          notifier: WriteAccess()..update(canWrite: true),
          child: MaterialApp(
            home: Scaffold(
              body: MultiBlocProvider(
                providers: [
                  BlocProvider(
                    create: (_) => CashRegistersCubit(
                      getRegisters: GetCashRegisters(registers),
                      getCurrent: GetCashRegisterCurrent(registers),
                      saveRegister: SaveCashRegister(registers),
                      setRegisterActive: SetCashRegisterActive(registers),
                      openShift: OpenCashShift(registers),
                      closeShift: CloseCashShift(registers),
                      getHistory: GetCashRegisterHistory(registers),
                      addExpense: AddShiftExpense(registers),
                      voidExpense: VoidShiftExpense(registers),
                      addMovement: AddShiftMovement(registers),
                      voidMovement: VoidShiftMovement(registers),
                      activeRegister: ActiveCashRegister(),
                    )..load(),
                  ),
                  BlocProvider(
                    create: (_) => EmployeesCubit(
                      getEmployees: GetEmployees(employees),
                      saveEmployee: SaveEmployee(employees),
                      setEmployeeActive: SetEmployeeActive(employees),
                    )..load(),
                  ),
                ],
                child: CashRegistersAdminPage(initialTab: tab),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Cajas: estado de cada una y quién la atiende', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('admin-tabs')), findsOneWidget);
    expect(find.text('Caja 1'), findsOneWidget);
    expect(find.textContaining('Abierta · Carlos desde las'), findsOneWidget);
    expect(find.text('Cerrada'), findsOneWidget);
    expect(find.text('Desactivada'), findsOneWidget);
    // Una caja desactivada no ofrece "usar en este equipo".
    expect(find.byKey(const Key('admin-register-use-r3')), findsNothing);
  });

  testWidgets('crear una caja nueva', (tester) async {
    when(
      () => registers.createRegister('Terraza'),
    ).thenAnswer((_) async => const CashRegister(id: 'r4', name: 'Terraza'));
    await pump(tester);
    await tester.tap(find.byKey(const Key('admin-register-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('register-name')), 'Terraza');
    await tester.tap(find.byKey(const Key('register-name-save')));
    await tester.pumpAndSettle();
    verify(() => registers.createRegister('Terraza')).called(1);
  });

  testWidgets('asignar una caja a este equipo', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('admin-register-device-r2')), findsNothing);
    await tester.tap(find.byKey(const Key('admin-register-use-r2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin-register-device-r2')), findsOneWidget);
    expect(find.text('Este equipo'), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-register-use-r2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin-register-device-r2')), findsNothing);
  });

  testWidgets('Cajeros: cédula parcial, en turno y restablecer PIN', (
    tester,
  ) async {
    when(
      () => employees.update(
        'e1',
        name: 'Carlos',
        pin: '135790',
        isActive: any(named: 'isActive'),
      ),
    ).thenAnswer((_) async => _carlos);
    await pump(tester, tab: 1);
    expect(find.byType(EmployeesView), findsOneWidget);
    expect(
      find.textContaining('CC ••••567 · En turno: Caja 1'),
      findsOneWidget,
    );
    expect(find.text('1234567'), findsNothing);
    expect(find.textContaining('CC ••••321 · Desactivado'), findsOneWidget);

    await tester.tap(find.byKey(const Key('employee-reset-pin-e1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('employee-new-pin')), '12');
    await tester.tap(find.byKey(const Key('employee-new-pin-save')));
    await tester.pumpAndSettle();
    expect(find.text('El PIN tiene entre 4 y 6 dígitos.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('employee-new-pin')), '135790');
    await tester.tap(find.byKey(const Key('employee-new-pin-save')));
    await tester.pumpAndSettle();
    verify(
      () => employees.update(
        'e1',
        name: 'Carlos',
        pin: '135790',
        isActive: any(named: 'isActive'),
      ),
    ).called(1);
    expect(find.text('Nuevo PIN guardado para Carlos.'), findsOneWidget);
  });

  testWidgets('sin cajas explica cómo empezar', (tester) async {
    when(() => registers.registers()).thenAnswer((_) async => const []);
    await pump(tester);
    expect(find.byKey(const Key('admin-registers-empty')), findsOneWidget);
    expect(find.byKey(const Key('admin-register-new')), findsOneWidget);
  });

  test('maskedDocument deja ver solo los últimos 3 dígitos', () {
    expect(maskedDocument('1234567'), 'CC ••••567');
    expect(maskedDocument('123'), 'CC 123');
  });
}
