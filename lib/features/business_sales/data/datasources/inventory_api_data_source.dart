import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../../domain/entities/product.dart';
import 'sales_api_data_source.dart';

/// Inventario del negocio en la API (`/business/inventory`).
class InventoryApiDataSource implements InventoryRepository {
  const InventoryApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/inventory';

  @override
  Future<InventoryOverview> overview() async {
    final response = await apiCall(() => _dio.get<Map<String, dynamic>>(_path));
    final json = response.data ?? const {};
    return InventoryOverview(
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          SalesApiDataSource.productFromJson(item as Map<String, dynamic>),
      ],
      tracked: (json['tracked'] as num?)?.toInt() ?? 0,
      low: (json['low'] as num?)?.toInt() ?? 0,
      out: (json['out'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<StockMovement> addEntry({
    required String productId,
    required int quantity,
    required int unitCost,
    String? supplierId,
    String? note,
  }) async {
    final text = note?.trim();
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/entries',
        data: {
          'productId': productId,
          'quantity': quantity,
          'unitCost': unitCost,
          'supplierId': ?supplierId,
          if (text != null && text.isNotEmpty) 'note': text,
        },
      ),
    );
    return movementFromJson(response.data!);
  }

  @override
  Future<StockMovement> adjust({
    required String productId,
    required int stock,
    required String reason,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/adjustments',
        data: {'productId': productId, 'stock': stock, 'reason': reason.trim()},
      ),
    );
    return movementFromJson(response.data!);
  }

  @override
  Future<void> configure({
    required String productId,
    required bool trackStock,
    int? minStock,
  }) async {
    await apiCall(
      () => _dio.patch<Map<String, dynamic>>(
        '/business/products/$productId',
        data: {'trackStock': trackStock, 'minStock': minStock},
      ),
    );
  }

  @override
  Future<({List<StockMovement> items, int total})> movements({
    String? productId,
    required int page,
    required int pageSize,
  }) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(
        '$_path/movements',
        queryParameters: {
          'productId': ?productId,
          'page': page,
          'pageSize': pageSize,
        },
      ),
    );
    final json = response.data ?? const {};
    return (
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          movementFromJson(item as Map<String, dynamic>),
      ],
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<InventoryValuation> valuation() async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>('$_path/valuation'),
    );
    return valuationFromJson(response.data ?? const {});
  }

  @override
  Future<InventoryVariation> variation({
    required DateTime from,
    required DateTime to,
    String? productId,
  }) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(
        '$_path/variation',
        queryParameters: {
          'from': dayParam(from),
          'to': dayParam(to),
          'productId': ?productId,
        },
      ),
    );
    final json = response.data ?? const {};
    return InventoryVariation(
      from: DateTime(from.year, from.month, from.day),
      to: DateTime(to.year, to.month, to.day),
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          if (item case final Map<String, dynamic> i)
            InventoryVariationItem(
              productId: i['productId'] as String? ?? '',
              productName: i['productName'] as String? ?? '',
              category: ProductCategory.fromApi(i['category'] as String?),
              initialStock: _int(i['initialStock']),
              entries: _int(i['entries']),
              sales: _int(i['sales']),
              adjustments: _int(i['adjustments']),
              cancellations: _int(i['cancellations']),
              finalStock: _int(i['finalStock']),
            ),
      ],
    );
  }

  /// `YYYY-MM-DD` del día local.
  static String dayParam(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static int _int(Object? value) => (value as num? ?? 0).round();

  static InventoryValuation valuationFromJson(Map<String, dynamic> json) =>
      InventoryValuation(
        totalCostValue: _int(json['totalCostValue']),
        totalSaleValue: _int(json['totalSaleValue']),
        categories: [
          for (final c in (json['categories'] as List<dynamic>? ?? const []))
            if (c case final Map<String, dynamic> c)
              InventoryValuationCategory(
                category: ProductCategory.fromApi(c['category'] as String?),
                costValue: _int(c['costValue']),
                saleValue: _int(c['saleValue']),
                items: [
                  for (final i in (c['items'] as List<dynamic>? ?? const []))
                    if (i case final Map<String, dynamic> i)
                      InventoryValuationItem(
                        productId: i['productId'] as String? ?? '',
                        productName: i['productName'] as String? ?? '',
                        category: ProductCategory.fromApi(
                          i['category'] as String?,
                        ),
                        stock: _int(i['stock']),
                        avgCost: (i['avgCost'] as num?)?.round(),
                        costValue: _int(i['costValue']),
                        price: _int(i['price']),
                        saleValue: _int(i['saleValue']),
                      ),
                ],
              ),
        ],
      );

  static StockMovement movementFromJson(Map<String, dynamic> json) =>
      StockMovement(
        id: json['id'] as String,
        productId: json['productId'] as String? ?? '',
        productName: json['productName'] as String? ?? '',
        type: StockMovementType.fromApi(json['type'] as String?),
        quantity: (json['quantity'] as num? ?? 0).toInt(),
        stockAfter: (json['stockAfter'] as num? ?? 0).toInt(),
        unitCost: (json['unitCost'] as num?)?.round(),
        supplierName: json['supplierName'] as String?,
        note: json['note'] as String?,
        createdByName: json['createdByName'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}
