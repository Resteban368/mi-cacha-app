import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/session/active_cash_register.dart';
import 'package:mi_cancha/core/session/shift_identities.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_register.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_shift.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_registers_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_registers_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import 'package:mocktail/mocktail.dart';

class _MockRegisters extends Mock implements CashRegistersRepository {}

const _who = (documentId: '1234567', pin: '2468');

CashShift _shift(String registerId, {String employee = 'Carlos'}) => CashShift(
  id: 'sh-$registerId',
  sessionId: 's',
  registerId: registerId,
  registerName: registerId,
  employeeName: employee,
  openingCash: 0,
  openedAt: DateTime(2026, 12, 10, 8),
  expectedCash: 0,
);

void main() {
  setUpAll(() {
    registerFallbackValue(_who);
    registerFallbackValue(CashShiftCloseType.parcial);
    registerFallbackValue(CashMovementType.ingreso);
  });

  late _MockRegisters repository;
  late DateTime clock;
  late ShiftIdentities identities;
  late ActiveCashRegister active;

  const caja1 = CashRegister(id: 'r1', name: 'Caja 1');
  const caja2 = CashRegister(id: 'r2', name: 'Caja 2');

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
    identities: identities,
  );

  /// Dos cajas; la primera con turno de Carlos.
  void stubOpenRegister() {
    when(() => repository.registers()).thenAnswer((_) async => [caja1, caja2]);
    when(() => repository.current('r1')).thenAnswer(
      (_) async =>
          CashRegisterCurrent(register: caja1, activeShift: _shift('r1')),
    );
    when(
      () => repository.current('r2'),
    ).thenAnswer((_) async => const CashRegisterCurrent(register: caja2));
  }

  setUp(() {
    repository = _MockRegisters();
    clock = DateTime(2026, 12, 13, 9);
    identities = ShiftIdentities(
      null,
      const Duration(minutes: 15),
      () => clock,
    );
    active = ActiveCashRegister();
  });

  group('identidad del cajero', () {
    test('al abrir el turno queda identificado en esa caja', () async {
      stubOpenRegister();
      when(
        () => repository.openShift(
          registerId: 'r1',
          credentials: _who,
          openingCash: 1000,
        ),
      ).thenAnswer((_) async => _shift('r1'));
      final cubit = build();
      await cubit.load();
      expect(cubit.identity('r1'), isNull);

      expect(await cubit.openShift('r1', _who, openingCash: 1000), isNull);
      expect(cubit.identity('r1'), _who);
      expect(cubit.state.identities, {'r1': 'Carlos'});
      // Otra caja no hereda la identidad.
      expect(cubit.identity('r2'), isNull);
    });

    test(
      'un pago exitoso deja identificado y no pide el PIN otra vez',
      () async {
        stubOpenRegister();
        when(
          () => repository.addExpense(
            registerId: 'r1',
            credentials: _who,
            supplierId: 'sup',
            amount: 5000,
            method: 'EFECTIVO',
            concept: 'Hielo',
          ),
        ).thenAnswer((_) async => throw UnimplementedError());
        final cubit = build();
        await cubit.load();
        identities.remember('r1', _who, name: 'Carlos');
        expect(cubit.identity('r1'), _who);
      },
    );

    test('un ingreso exitoso renueva la identidad', () async {
      stubOpenRegister();
      when(
        () => repository.addMovement(
          registerId: 'r1',
          credentials: _who,
          type: CashMovementType.ingreso,
          amount: 20000,
          reason: 'Monedas',
        ),
      ).thenAnswer(
        (_) async => CashMovement(
          id: 'm1',
          type: CashMovementType.ingreso,
          amount: 20000,
          reason: 'Monedas',
          createdAt: DateTime(2026, 12, 13, 9),
        ),
      );
      final cubit = build();
      await cubit.load();
      expect(cubit.identity('r1'), isNull);

      final error = await cubit.addMovement('r1', _who, (
        type: CashMovementType.ingreso,
        amount: 20000,
        reason: 'Monedas',
      ));
      expect(error, isNull);
      expect(cubit.identity('r1'), _who);
      expect(cubit.state.identities['r1'], 'Carlos');
    });

    test('si la API rechaza el PIN, se olvida al cajero', () async {
      stubOpenRegister();
      when(
        () => repository.addMovement(
          registerId: 'r1',
          credentials: any(named: 'credentials'),
          type: any(named: 'type'),
          amount: any(named: 'amount'),
          reason: any(named: 'reason'),
        ),
      ).thenThrow(
        const ApiException(
          ApiErrorKind.forbidden,
          message: 'Esta caja la tiene otro cajero',
        ),
      );
      final cubit = build();
      await cubit.load();
      identities.remember('r1', _who, name: 'Carlos');

      final error = await cubit.addMovement('r1', _who, (
        type: CashMovementType.retiro,
        amount: 1000,
        reason: 'Recogida de dinero',
      ));
      expect(error, 'Esta caja la tiene otro cajero');
      expect(cubit.identity('r1'), isNull);
    });

    test('un error que no es del PIN conserva la identidad', () async {
      stubOpenRegister();
      when(
        () => repository.addMovement(
          registerId: 'r1',
          credentials: any(named: 'credentials'),
          type: any(named: 'type'),
          amount: any(named: 'amount'),
          reason: any(named: 'reason'),
        ),
      ).thenThrow(
        const ApiException(ApiErrorKind.badRequest, message: 'Monto inválido'),
      );
      final cubit = build();
      await cubit.load();
      identities.remember('r1', _who, name: 'Carlos');

      await cubit.addMovement('r1', _who, (
        type: CashMovementType.retiro,
        amount: 1000,
        reason: 'Recogida de dinero',
      ));
      expect(cubit.identity('r1'), _who);
    });

    test('entregar o cerrar el turno la olvida', () async {
      stubOpenRegister();
      when(
        () => repository.closeShift(
          registerId: 'r1',
          credentials: _who,
          countedCash: 0,
          closeType: CashShiftCloseType.parcial,
        ),
      ).thenAnswer((_) async => _shift('r1'));
      final cubit = build();
      await cubit.load();
      identities.remember('r1', _who, name: 'Carlos');
      await cubit.load();
      expect(cubit.state.identities, {'r1': 'Carlos'});

      final result = await cubit.closeShift(
        'r1',
        _who,
        countedCash: 0,
        closeType: CashShiftCloseType.parcial,
      );
      expect(result.error, isNull);
      expect(cubit.identity('r1'), isNull);
      expect(cubit.state.identities, isEmpty);
    });

    test('tras 15 minutos sin actividad vuelve a pedir el PIN', () async {
      stubOpenRegister();
      final cubit = build();
      await cubit.load();
      identities.remember('r1', _who, name: 'Carlos');
      await cubit.load();
      expect(cubit.identity('r1'), _who);

      clock = clock.add(const Duration(minutes: 16));
      expect(cubit.identity('r1'), isNull);
      expect(cubit.state.identities, isEmpty);
    });

    test('"Cambiar" la olvida a mano', () async {
      stubOpenRegister();
      final cubit = build();
      await cubit.load();
      identities.remember('r1', _who, name: 'Carlos');
      await cubit.load();
      cubit.forgetIdentity('r1');
      expect(cubit.identity('r1'), isNull);
    });
  });

  group('caja de este equipo', () {
    test('al cargar, esa caja es la elegida y recibe los cobros', () async {
      stubOpenRegister();
      final cubit = build();
      await cubit.load();
      await cubit.assignToDevice('r1');
      expect(cubit.state.deviceRegisterId, 'r1');
      expect(active.id, 'r1');

      // Mirar otra pestaña no desvía los cobros de este equipo.
      cubit.select('r2');
      expect(cubit.state.selectedId, 'r2');
      expect(active.id, 'r1');

      await cubit.assignToDevice(null);
      expect(cubit.state.deviceRegisterId, isNull);
    });

    test('si la caja del equipo está cerrada, no manda los cobros', () async {
      stubOpenRegister();
      final cubit = build();
      await cubit.load();
      await cubit.assignToDevice('r2');
      expect(active.id, isNull);
    });
  });

  group('ShiftIdentities', () {
    test('se olvida sola, por caja y al limpiar', () {
      identities.remember('a', _who, name: 'Ana');
      identities.remember('b', _who);
      expect(identities.nameOf('a'), 'Ana');
      expect(identities.who('b'), _who);
      clock = clock.add(const Duration(minutes: 16));
      expect(identities.who('a'), isNull);
      identities.remember('a', _who);
      identities.clear();
      expect(identities.who('a'), isNull);
    });
  });
}
