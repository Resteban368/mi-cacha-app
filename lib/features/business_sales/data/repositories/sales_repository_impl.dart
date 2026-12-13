import '../../domain/entities/new_sale.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sales_repository.dart';
import '../datasources/sales_data_source.dart';

class SalesRepositoryImpl implements SalesRepository {
  const SalesRepositoryImpl(this._dataSource);

  final SalesDataSource _dataSource;

  @override
  Future<List<Product>> getProducts({bool includeInactive = false}) =>
      _dataSource.getProducts(includeInactive: includeInactive);

  @override
  Future<Product> createProduct({
    required String name,
    required ProductCategory category,
    required int price,
    String? code,
    String? unitId,
  }) => _dataSource.createProduct(
    name: name,
    category: category,
    price: price,
    code: code,
    unitId: unitId,
  );

  @override
  Future<Product> updateProduct(
    String id, {
    String? name,
    ProductCategory? category,
    int? price,
    String? code,
    String? unitId,
    bool? isActive,
  }) => _dataSource.updateProduct(
    id,
    name: name,
    category: category,
    price: price,
    code: code,
    unitId: unitId,
    isActive: isActive,
  );

  @override
  Future<List<Sale>> getSales(DateTime day) => _dataSource.getSales(day);

  @override
  Future<Sale> createSale(NewSale sale) => _dataSource.createSale(sale);

  @override
  Future<Sale> voidSale(String id, String reason) =>
      _dataSource.voidSale(id, reason);
}
