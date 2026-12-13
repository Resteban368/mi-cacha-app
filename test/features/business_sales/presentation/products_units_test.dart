import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/catalogs/domain/entities/app_catalogs.dart';
import 'package:mi_cancha/core/catalogs/domain/entities/catalog_presentation_unit.dart';
import 'package:mi_cancha/core/catalogs/domain/usecases/get_catalogs.dart';
import 'package:mi_cancha/core/usecase/usecase.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/sales_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/products_cubit.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetProducts extends Mock implements GetProducts {}

class _MockSaveProduct extends Mock implements SaveProduct {}

class _MockSetActive extends Mock implements SetProductActive {}

class _MockGetCatalogs extends Mock implements GetCatalogs {}

const _kg = CatalogPresentationUnit(
  id: 'u-kg',
  code: 'KILOGRAMO',
  name: 'Kilogramo',
  abbreviation: 'kg',
);

void main() {
  late _MockGetProducts getProducts;
  late _MockGetCatalogs getCatalogs;

  setUpAll(() => registerFallbackValue(const NoParams()));

  setUp(() {
    getProducts = _MockGetProducts();
    getCatalogs = _MockGetCatalogs();
    when(() => getProducts(true)).thenAnswer(
      (_) async => const [Product(id: 'p1', name: 'Hielo', price: 3000)],
    );
  });

  ProductsCubit build() => ProductsCubit(
    getProducts: getProducts,
    saveProduct: _MockSaveProduct(),
    setProductActive: _MockSetActive(),
    getCatalogs: getCatalogs,
  );

  test('carga las unidades del catálogo junto con los productos', () async {
    when(() => getCatalogs(any())).thenAnswer(
      (_) async => const AppCatalogs(
        amenities: [],
        paymentMethods: [],
        presentationUnits: [_kg],
      ),
    );
    final cubit = build();
    await cubit.load();
    expect(cubit.state.load, ProductsLoad.ready);
    expect(cubit.state.units, [_kg]);
    expect(cubit.state.products, hasLength(1));
  });

  test('si el catálogo falla, los productos igual se muestran', () async {
    when(() => getCatalogs(any())).thenThrow(Exception('sin red'));
    final cubit = build();
    await cubit.load();
    expect(cubit.state.load, ProductsLoad.ready);
    expect(cubit.state.units, isEmpty);
    expect(cubit.state.products, hasLength(1));
  });
}
