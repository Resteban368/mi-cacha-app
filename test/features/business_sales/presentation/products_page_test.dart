import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/session/business_modules.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/sales_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/products_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/sale_cart_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/pages/products_page.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetProducts extends Mock implements GetProducts {}

class _MockSaveProduct extends Mock implements SaveProduct {}

class _MockSetActive extends Mock implements SetProductActive {}

class _MockCreateSale extends Mock implements CreateSale {}

List<Product> _many(int n) => [
  for (var i = 1; i <= n; i++)
    Product(
      id: 'p$i',
      name: 'Producto ${i.toString().padLeft(2, '0')}',
      code: 'P-${i.toString().padLeft(4, '0')}',
      price: 1000 * i,
    ),
];

void main() {
  late _MockGetProducts getProducts;

  setUpAll(() => registerFallbackValue(false));

  setUp(() => getProducts = _MockGetProducts());

  Future<void> pump(WidgetTester tester, Size size) async {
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
              body: BlocProvider(
                create: (_) => ProductsCubit(
                  getProducts: getProducts,
                  saveProduct: _MockSaveProduct(),
                  setProductActive: _MockSetActive(),
                )..load(),
                child: const ProductsPage(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('ProductsPage', () {
    testWidgets('tabla ancha: pagina de 15 en 15', (tester) async {
      when(() => getProducts(any())).thenAnswer((_) async => _many(32));
      await pump(tester, const Size(1280, 1400));

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('1–15 de 32'), findsOneWidget);
      expect(find.text('P-0001'), findsOneWidget);
      expect(find.text('Producto 16'), findsNothing);

      await tester.tap(find.byKey(const Key('products-next')));
      await tester.pumpAndSettle();
      expect(find.text('16–30 de 32'), findsOneWidget);
      expect(find.text('Producto 16'), findsOneWidget);

      await tester.tap(find.byKey(const Key('products-next')));
      await tester.pumpAndSettle();
      expect(find.text('31–32 de 32'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('products-next')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('busca por código y vuelve a la primera página', (
      tester,
    ) async {
      when(() => getProducts(any())).thenAnswer((_) async => _many(32));
      await pump(tester, const Size(1280, 1400));
      await tester.tap(find.byKey(const Key('products-next')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('products-search')),
        'p-0007',
      );
      await tester.pumpAndSettle();
      expect(find.text('1–1 de 1'), findsOneWidget);
      expect(find.text('Producto 07'), findsOneWidget);
      expect(find.byKey(const Key('products-next')), findsNothing);

      await tester.enterText(find.byKey(const Key('products-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('products-no-match')), findsOneWidget);
    });

    testWidgets('el lápiz abre la edición con código y precio', (tester) async {
      when(() => getProducts(any())).thenAnswer((_) async => _many(3));
      await pump(tester, const Size(1280, 900));

      await tester.tap(find.byKey(const Key('product-edit-p2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('product-code')), findsOneWidget);
      expect(find.text('P-0002'), findsWidgets);
    });

    testWidgets('pantalla angosta: tarjetas con lápiz de editar', (
      tester,
    ) async {
      when(() => getProducts(any())).thenAnswer((_) async => _many(3));
      await pump(tester, const Size(390, 900));

      expect(find.byType(DataTable), findsNothing);
      expect(find.byKey(const Key('product-edit-p1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('product-edit-p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('product-code')), findsOneWidget);
    });
  });

  test('Ventas: la búsqueda encuentra productos por código', () async {
    final getProducts = _MockGetProducts();
    when(() => getProducts(any())).thenAnswer((_) async => _many(12));
    final cubit = SaleCartCubit(
      getProducts: getProducts,
      createSale: _MockCreateSale(),
    );
    await cubit.load();
    cubit.search('p-0011');
    expect(cubit.state.visibleProducts.map((p) => p.name), ['Producto 11']);
    cubit.search('Producto 03');
    expect(cubit.state.visibleProducts.map((p) => p.code), ['P-0003']);
    cubit.search('');
    expect(cubit.state.visibleProducts, hasLength(12));
    await cubit.close();
  });
}
