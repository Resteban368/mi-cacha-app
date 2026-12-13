import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/cash_limit_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/cash_registers_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_limit.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_limit_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/cash_registers_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_limit_usecases.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/cash_registers_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/cash_limit_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/widgets/cash_limit_widgets.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/api_dio.dart';
import '../../helpers/fake_http_adapter.dart';

class _MockLimits extends Mock implements CashLimitRepository {}

class _MockRegisters extends Mock implements CashRegistersRepository {}

void main() {
  group('CashLimit', () {
    const limit = CashLimit(limit: 2000000);

    test('ok por debajo del 90%, aviso desde ahí y tope al llegar', () {
      expect(limit.levelFor(1799999), CashLimitLevel.ok);
      expect(limit.levelFor(1800000), CashLimitLevel.warning);
      expect(limit.levelFor(1999999), CashLimitLevel.warning);
      expect(limit.levelFor(2000000), CashLimitLevel.reached);
      expect(limit.levelFor(2500000), CashLimitLevel.reached);
    });

    test('el porcentaje de aviso es configurable', () {
      const at75 = CashLimit(limit: 2000000, warnPercent: 75);
      expect(at75.levelFor(1500000), CashLimitLevel.warning);
      expect(limit.levelFor(1500000), CashLimitLevel.ok);
    });

    test('sin tope nunca avisa', () {
      const none = CashLimit();
      expect(none.enabled, isFalse);
      expect(none.levelFor(999999999), CashLimitLevel.ok);
      expect(none.percentFor(100), 0);
    });

    test('porcentaje y lo que falta', () {
      expect(limit.percentFor(500000), 25);
      expect(limit.percentFor(2300000), 115);
      expect(limit.remainingFor(500000), 1500000);
      expect(limit.remainingFor(2300000), 0);
    });
  });

  group('CashLimitApiDataSource', () {
    late FakeHttpAdapter adapter;
    late CashLimitApiDataSource source;

    setUp(() {
      adapter = FakeHttpAdapter(
        (_) => (200, {'limit': 2000000, 'warnPercent': 85, 'status': null}),
      );
      source = CashLimitApiDataSource(apiDio(adapter));
    });

    test('lee el tope', () async {
      final limit = await source.get();
      expect(adapter.requests.single.path, endsWith('/business/cash/limit'));
      expect(limit, const CashLimit(limit: 2000000, warnPercent: 85));
    });

    test('sin tope viene null', () async {
      adapter.handler = (_) => (200, {'limit': null, 'warnPercent': 90});
      expect((await source.get()).enabled, isFalse);
    });

    test('guarda el tope y el porcentaje; null lo quita', () async {
      await source.save(const CashLimit(limit: 2000000, warnPercent: 85));
      expect(adapter.requests.last.method, 'PUT');
      expect(adapter.requests.last.data, {'limit': 2000000, 'warnPercent': 85});
      await source.save(const CashLimit());
      expect(adapter.requests.last.data, {'limit': null, 'warnPercent': 90});
    });
  });

  group('SaveCashLimit', () {
    late _MockLimits repository;
    late SaveCashLimit save;

    setUp(() {
      repository = _MockLimits();
      save = SaveCashLimit(repository);
      when(() => repository.save(any())).thenAnswer((i) async {
        return i.positionalArguments.first as CashLimit;
      });
    });

    setUpAll(() => registerFallbackValue(const CashLimit()));

    test('valida el mínimo, el máximo y el porcentaje', () {
      expect(() => save(const CashLimit(limit: 500)), throwsArgumentError);
      expect(
        () => save(const CashLimit(limit: 2000000000)),
        throwsArgumentError,
      );
      expect(
        () => save(const CashLimit(limit: 100000, warnPercent: 100)),
        throwsArgumentError,
      );
      expect(
        () => save(const CashLimit(limit: 100000, warnPercent: 0)),
        throwsArgumentError,
      );
      verifyNever(() => repository.save(any()));
    });

    test('quitar el tope es válido', () async {
      await save(const CashLimit());
      verify(() => repository.save(const CashLimit())).called(1);
    });
  });

  group('recogida del administrador', () {
    late _MockRegisters repository;
    late AddShiftMovement add;

    setUpAll(() => registerFallbackValue(CashMovementType.retiro));

    setUp(() {
      repository = _MockRegisters();
      add = AddShiftMovement(repository);
      when(
        () => repository.addMovement(
          registerId: any(named: 'registerId'),
          credentials: any(named: 'credentials'),
          type: any(named: 'type'),
          amount: any(named: 'amount'),
          reason: any(named: 'reason'),
        ),
      ).thenAnswer(
        (_) async => CashMovement(
          id: 'm1',
          type: CashMovementType.retiro,
          amount: 500000,
          reason: 'Recogida',
          createdAt: DateTime(2026),
        ),
      );
    });

    test('un retiro sin PIN pasa (lo hace el administrador)', () async {
      await add((
        registerId: 'r1',
        who: null,
        type: CashMovementType.retiro,
        amount: 500000,
        reason: 'Recogida por tope',
      ));
      verify(
        () => repository.addMovement(
          registerId: 'r1',
          credentials: null,
          type: CashMovementType.retiro,
          amount: 500000,
          reason: 'Recogida por tope',
        ),
      ).called(1);
    });

    test('un ingreso sin PIN no se acepta', () {
      expect(
        () => add((
          registerId: 'r1',
          who: null,
          type: CashMovementType.ingreso,
          amount: 1000,
          reason: 'Cambio',
        )),
        throwsArgumentError,
      );
    });

    test('la API no manda cédula ni PIN cuando es el administrador', () async {
      final adapter = FakeHttpAdapter(
        (_) => (
          200,
          {
            'id': 'm1',
            'type': 'RETIRO',
            'amount': 500000,
            'reason': 'Recogida',
            'createdAt': '2026-12-13T10:00:00Z',
            'createdByName': 'Esteban (administrador)',
          },
        ),
      );
      await CashRegistersApiDataSource(apiDio(adapter)).addMovement(
        registerId: 'r1',
        type: CashMovementType.retiro,
        amount: 500000,
        reason: 'Recogida',
      );
      expect(adapter.requests.single.data, {
        'registerId': 'r1',
        'type': 'RETIRO',
        'amount': 500000,
        'reason': 'Recogida',
      });
    });
  });

  group('CashLimitCubit y avisos', () {
    late _MockLimits repository;
    late CashLimitCubit cubit;

    setUpAll(() => registerFallbackValue(const CashLimit()));

    setUp(() {
      repository = _MockLimits();
      cubit = CashLimitCubit(
        getLimit: GetCashLimit(repository),
        saveLimit: SaveCashLimit(repository),
      );
      when(
        () => repository.get(),
      ).thenAnswer((_) async => const CashLimit(limit: 1000000));
      when(() => repository.save(any())).thenAnswer((i) async {
        return i.positionalArguments.first as CashLimit;
      });
    });

    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      bool provide = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: provide
                ? BlocProvider.value(value: cubit, child: child)
                : child,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    test('carga el tope y lo guarda', () async {
      await cubit.load();
      expect(cubit.state.loaded, isTrue);
      expect(cubit.state.limit.limit, 1000000);

      final error = await cubit.save(const CashLimit(limit: 3000000));
      expect(error, isNull);
      expect(cubit.state.limit.limit, 3000000);
    });

    test('un tope inválido devuelve el error y no cambia nada', () async {
      await cubit.load();
      final error = await cubit.save(const CashLimit(limit: 10));
      expect(error, contains('al menos'));
      expect(cubit.state.limit.limit, 1000000);
    });

    test('si no carga, no avisa (loaded sigue en false)', () async {
      when(() => repository.get()).thenThrow(Exception('sin red'));
      await cubit.load();
      expect(cubit.state.loaded, isFalse);
    });

    testWidgets('por debajo del aviso no muestra nada', (tester) async {
      await cubit.load();
      await pump(tester, const CashLimitNotice(cash: 500000));
      expect(find.byKey(const Key('cash-limit-warning')), findsNothing);
      expect(find.byKey(const Key('cash-limit-reached')), findsNothing);
    });

    testWidgets('al 90% recuerda hacer la recogida', (tester) async {
      await cubit.load();
      await pump(tester, CashLimitNotice(cash: 900000, onPickup: () {}));
      expect(find.byKey(const Key('cash-limit-warning')), findsOneWidget);
      expect(find.textContaining('(90%)'), findsOneWidget);
      expect(find.byKey(const Key('cash-limit-pickup')), findsOneWidget);
    });

    testWidgets('al llegar al tope dice que no se cobra más en efectivo', (
      tester,
    ) async {
      await cubit.load();
      var picked = false;
      await pump(
        tester,
        CashLimitNotice(cash: 1000000, onPickup: () => picked = true),
      );
      expect(find.byKey(const Key('cash-limit-reached')), findsOneWidget);
      expect(find.textContaining('No se aceptan más cobros'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cash-limit-pickup')));
      expect(picked, isTrue);
    });

    testWidgets('sin tope configurado no avisa aunque haya mucho efectivo', (
      tester,
    ) async {
      when(() => repository.get()).thenAnswer((_) async => const CashLimit());
      await cubit.load();
      await pump(tester, const CashLimitNotice(cash: 99999999));
      expect(find.byKey(const Key('cash-limit-reached')), findsNothing);
    });

    testWidgets('sin el cubit en pantalla no falla ni muestra nada', (
      tester,
    ) async {
      await pump(tester, const CashLimitNotice(cash: 99999999), provide: false);
      expect(find.byKey(const Key('cash-limit-reached')), findsNothing);
    });

    testWidgets('el aviso aparece al cambiar el efectivo (reactivo)', (
      tester,
    ) async {
      await cubit.load();
      final cash = ValueNotifier<num>(100000);
      await pump(
        tester,
        ValueListenableBuilder<num>(
          valueListenable: cash,
          builder: (_, value, _) => CashLimitNotice(cash: value),
        ),
      );
      expect(find.byKey(const Key('cash-limit-warning')), findsNothing);
      cash.value = 950000;
      await tester.pump();
      expect(find.byKey(const Key('cash-limit-warning')), findsOneWidget);
    });

    testWidgets('el diálogo fija el tope y el porcentaje', (tester) async {
      await cubit.load();
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showCashLimitDialog(context),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('cash-limit-amount')),
        '2500000',
      );
      await tester.enterText(find.byKey(const Key('cash-limit-warn')), '80');
      await tester.tap(find.byKey(const Key('cash-limit-save')));
      await tester.pumpAndSettle();

      verify(
        () => repository.save(const CashLimit(limit: 2500000, warnPercent: 80)),
      ).called(1);
      expect(find.textContaining('Tope fijado en'), findsOneWidget);
    });

    testWidgets('el diálogo quita el tope', (tester) async {
      await cubit.load();
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showCashLimitDialog(context),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cash-limit-remove')));
      await tester.pumpAndSettle();

      verify(() => repository.save(const CashLimit())).called(1);
      expect(find.textContaining('Tope de caja quitado'), findsOneWidget);
    });

    testWidgets('sin escribir el tope pide completarlo', (tester) async {
      when(() => repository.get()).thenAnswer((_) async => const CashLimit());
      await cubit.load();
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showCashLimitDialog(context),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cash-limit-save')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cash-limit-error')), findsOneWidget);
      verifyNever(() => repository.save(any()));
    });
  });
}
