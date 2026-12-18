import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/session/business_modules.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/stock_count.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/stock_count_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/stock_count_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/stock_counts_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/stock_count_page.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/stock_counts_page.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements StockCountRepository {}

StockCount _count({
  StockCountStatus status = StockCountStatus.abierto,
  double? hieloCounted,
  double? aguaCounted,
}) {
  final items = [
    StockCountItem(
      productId: 'hielo',
      productName: 'Hielo',
      expectedStock: 10,
      countedStock: hieloCounted,
      unitCost: 1000,
    ),
    StockCountItem(
      productId: 'agua',
      productName: 'Agua',
      expectedStock: 4,
      countedStock: aguaCounted,
      unitCost: 2500,
    ),
  ];
  return StockCount(
    id: 'c1',
    status: status,
    name: 'Diciembre',
    createdAt: DateTime(2026, 12, 18),
    items: items,
    summary: StockCountSummary(
      products: items.length,
      counted: items.where((i) => i.isCounted).length,
    ),
  );
}

void main() {
  late _MockRepository repository;

  setUpAll(() {
    registerFallbackValue(StockAdjustmentReason.conteo);
    registerFallbackValue(<StockCountLine>[]);
  });

  setUp(() => repository = _MockRepository());

  StockCountCubit buildCubit() => StockCountCubit(
    getCount: GetStockCount(repository),
    saveCount: SaveStockCount(repository),
    approveCount: ApproveStockCount(repository),
    cancelCount: CancelStockCount(repository),
  );

  group('StockCountCubit', () {
    test('lo escrito se valora al instante, sin guardar', () async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      final cubit = buildCubit();
      await cubit.load('c1');

      cubit
        ..setCounted('hielo', 8) // faltan 2 × 1000
        ..setCounted('agua', 5); // sobra 1 × 2500

      final s = cubit.state.summary;
      expect(s.counted, 2);
      expect(s.withDifference, 2);
      expect(s.shortageValue, 2000);
      expect(s.surplusValue, 2500);
      expect(cubit.state.isDirty, isTrue);
      expect(cubit.state.differenceOf(cubit.state.count!.items.first), -2);
      verifyNever(() => repository.save(any(), any()));
    });

    test('volver al valor guardado no deja nada pendiente', () async {
      when(
        () => repository.detail('c1'),
      ).thenAnswer((_) async => _count(hieloCounted: 8));
      final cubit = buildCubit();
      await cubit.load('c1');

      cubit.setCounted('hielo', 9);
      expect(cubit.state.isDirty, isTrue);
      cubit.setCounted('hielo', 8);
      expect(cubit.state.isDirty, isFalse);
    });

    test('guardar manda lo escrito (también lo borrado) y limpia', () async {
      when(
        () => repository.detail('c1'),
      ).thenAnswer((_) async => _count(aguaCounted: 4));
      when(
        () => repository.save(any(), any()),
      ).thenAnswer((_) async => _count(hieloCounted: 8, aguaCounted: null));
      final cubit = buildCubit();
      await cubit.load('c1');
      cubit
        ..setCounted('hielo', 8)
        ..setCounted('agua', null);

      expect(await cubit.save(), isNull);

      final lines =
          verify(() => repository.save('c1', captureAny())).captured.single
              as List<StockCountLine>;
      expect(lines, [
        (productId: 'hielo', countedStock: 8.0),
        (productId: 'agua', countedStock: null),
      ]);
      expect(cubit.state.isDirty, isFalse);
      expect(cubit.state.busy, isFalse);
    });

    test('aprobar guarda primero y luego aprueba con el motivo', () async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      when(
        () => repository.save(any(), any()),
      ).thenAnswer((_) async => _count(hieloCounted: 8));
      when(() => repository.approve(any(), any())).thenAnswer(
        (_) async => _count(status: StockCountStatus.aprobado, hieloCounted: 8),
      );
      final cubit = buildCubit();
      await cubit.load('c1');
      cubit.setCounted('hielo', 8);

      expect(await cubit.approve(StockAdjustmentReason.rotura), isNull);

      verifyInOrder([
        () => repository.save('c1', any()),
        () => repository.approve('c1', StockAdjustmentReason.rotura),
      ]);
      expect(cubit.state.count!.status, StockCountStatus.aprobado);
    });

    test('si guardar falla no aprueba y devuelve el error', () async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      when(
        () => repository.save(any(), any()),
      ).thenThrow(const ApiException(ApiErrorKind.network));
      final cubit = buildCubit();
      await cubit.load('c1');
      cubit.setCounted('hielo', 8);

      expect(
        await cubit.approve(StockAdjustmentReason.conteo),
        contains('Sin conexión'),
      );
      verifyNever(() => repository.approve(any(), any()));
      expect(cubit.state.isDirty, isTrue);
    });

    test('un conflicto de la API llega como mensaje', () async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      when(() => repository.cancel('c1')).thenThrow(
        const ApiException(
          ApiErrorKind.conflict,
          message: 'El conteo ya está cerrado',
        ),
      );
      final cubit = buildCubit();
      await cubit.load('c1');
      expect(await cubit.cancel(), 'El conteo ya está cerrado');
    });

    test('los filtros miran lo guardado y la búsqueda el nombre', () async {
      when(
        () => repository.detail('c1'),
      ).thenAnswer((_) async => _count(hieloCounted: 10, aguaCounted: 3));
      final cubit = buildCubit();
      await cubit.load('c1');

      cubit.filter(StockCountFilter.differences);
      expect(cubit.state.visible.map((i) => i.productId), ['agua']);
      cubit.filter(StockCountFilter.pending);
      expect(cubit.state.visible, isEmpty);
      cubit
        ..filter(StockCountFilter.all)
        ..search('hie');
      expect(cubit.state.visible.map((i) => i.productId), ['hielo']);
    });
  });

  group('casos de uso', () {
    test('no guarda sin líneas ni contados negativos', () {
      final save = SaveStockCount(repository);
      expect(() => save((id: 'c1', lines: const [])), throwsArgumentError);
      expect(
        () => save((
          id: 'c1',
          lines: const [(productId: 'a', countedStock: -1.0)],
        )),
        throwsArgumentError,
      );
    });

    test('iniciar quita espacios y no manda textos vacíos', () async {
      when(
        () => repository.start(
          name: any(named: 'name'),
          note: any(named: 'note'),
        ),
      ).thenAnswer((_) async => _count());
      await StartStockCount(repository)((name: '  Nevera ', note: ' '));
      verify(() => repository.start(name: 'Nevera', note: null)).called(1);
    });
  });

  group('páginas', () {
    Future<void> pump(WidgetTester tester, Widget page, Object cubit) async {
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
                body: cubit is StockCountCubit
                    ? BlocProvider.value(value: cubit, child: page)
                    : BlocProvider.value(
                        value: cubit as StockCountsCubit,
                        child: page,
                      ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('contar muestra la diferencia y habilita guardar', (
      tester,
    ) async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      final cubit = buildCubit();
      await cubit.load('c1');
      await pump(tester, const StockCountPage(), cubit);

      for (final id in ['hielo', 'agua']) {
        expect(
          tester.widget<Text>(find.byKey(Key('count-diff-$id'))).data,
          'Sin contar',
        );
      }
      final save = find.byKey(const Key('count-save'));
      expect(tester.widget<OutlinedButton>(save).onPressed, isNull);

      await tester.enterText(find.byKey(const Key('count-input-hielo')), '8');
      await tester.pump();

      expect(find.text('Faltan 2 und'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(save).onPressed, isNotNull);
      expect(find.text(r'$2.000'), findsWidgets); // faltante

      await tester.enterText(find.byKey(const Key('count-input-hielo')), '');
      await tester.pump();
      expect(tester.widget<OutlinedButton>(save).onPressed, isNull);
    });

    testWidgets('aprobar pide el motivo y manda el elegido', (tester) async {
      when(() => repository.detail('c1')).thenAnswer((_) async => _count());
      when(
        () => repository.save(any(), any()),
      ).thenAnswer((_) async => _count(hieloCounted: 8));
      when(() => repository.approve(any(), any())).thenAnswer(
        (_) async => _count(status: StockCountStatus.aprobado, hieloCounted: 8),
      );
      final cubit = buildCubit();
      await cubit.load('c1');
      await pump(tester, const StockCountPage(), cubit);

      await tester.enterText(find.byKey(const Key('count-input-hielo')), '8');
      await tester.pump();
      await tester.tap(find.byKey(const Key('count-approve')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('approve-reason-VENCIDO')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('count-approve-confirm')));
      await tester.pumpAndSettle();

      verify(
        () => repository.approve('c1', StockAdjustmentReason.vencido),
      ).called(1);
      // Aprobado: ya no hay campos para contar.
      expect(find.byKey(const Key('count-input-hielo')), findsNothing);
      expect(find.byKey(const Key('count-approve')), findsNothing);
    });

    testWidgets('el listado muestra el conteo en curso y el historial', (
      tester,
    ) async {
      when(
        () => repository.list(
          status: any(named: 'status'),
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => (
          items: [
            _count(),
            StockCount(
              id: 'c0',
              status: StockCountStatus.aprobado,
              name: 'Noviembre',
              createdAt: DateTime(2026, 11, 30),
              summary: const StockCountSummary(
                products: 12,
                counted: 12,
                withDifference: 3,
                shortageValue: 5000,
              ),
            ),
          ],
          total: 2,
        ),
      );
      final cubit = StockCountsCubit(
        getCounts: GetStockCounts(repository),
        startCount: StartStockCount(repository),
      );
      await cubit.load();
      await pump(tester, const StockCountsPage(), cubit);

      expect(find.byKey(const Key('count-open-card')), findsOneWidget);
      expect(find.byKey(const Key('count-start')), findsNothing);
      expect(find.text('Noviembre'), findsOneWidget);
      expect(find.text('−\$5.000'), findsOneWidget);
    });
  });
}
