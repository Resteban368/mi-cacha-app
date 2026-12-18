import 'package:dio/dio.dart';

import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/repositories/stock_count_repository.dart';

/// Conteos físicos del negocio en la API (`/business/inventory/counts`).
class StockCountApiDataSource implements StockCountRepository {
  const StockCountApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/inventory/counts';

  @override
  Future<({List<StockCount> items, int total})> list({
    StockCountStatus? status,
    required int page,
    required int pageSize,
  }) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(
        _path,
        queryParameters: {
          'status': ?status?.apiCode,
          'page': page,
          'pageSize': pageSize,
        },
      ),
    );
    final json = response.data ?? const {};
    return (
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          countFromJson(item as Map<String, dynamic>),
      ],
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<StockCount> detail(String id) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>('$_path/$id'),
    );
    return countFromJson(response.data!);
  }

  @override
  Future<StockCount> start({String? name, String? note}) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        _path,
        data: {'name': ?name, 'note': ?note},
      ),
    );
    return countFromJson(response.data!);
  }

  @override
  Future<StockCount> save(String id, List<StockCountLine> lines) async {
    final response = await apiCall(
      () => _dio.patch<Map<String, dynamic>>(
        '$_path/$id/items',
        data: {
          'items': [
            for (final line in lines)
              {'productId': line.productId, 'countedStock': line.countedStock},
          ],
        },
      ),
    );
    return countFromJson(response.data!);
  }

  @override
  Future<StockCount> approve(
    String id,
    StockAdjustmentReason reasonType,
  ) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/$id/approve',
        data: {'reasonType': reasonType.apiCode},
      ),
    );
    return countFromJson(response.data!);
  }

  @override
  Future<StockCount> cancel(String id) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>('$_path/$id/cancel'),
    );
    return countFromJson(response.data!);
  }

  static double _qty(Object? value) => (value as num? ?? 0).toDouble();

  static double? _qtyOrNull(Object? value) => (value as num?)?.toDouble();

  static int _int(Object? value) => (value as num? ?? 0).round();

  static StockCount countFromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    return StockCount(
      id: json['id'] as String,
      status: StockCountStatus.fromApi(json['status'] as String?),
      name: json['name'] as String?,
      note: json['note'] as String?,
      createdByName: json['createdByName'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      closedAt: switch (json['closedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
      closedByName: json['closedByName'] as String?,
      summary: StockCountSummary(
        products: _int(summary['products']),
        counted: _int(summary['counted']),
        withDifference: _int(summary['withDifference']),
        shortageValue: _int(summary['shortageValue']),
        surplusValue: _int(summary['surplusValue']),
      ),
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          if (item case final Map<String, dynamic> i)
            StockCountItem(
              productId: i['productId'] as String? ?? '',
              productName: i['productName'] as String? ?? '',
              code: i['code'] as String?,
              unit: switch (i['unit']) {
                final Map<String, dynamic> unit =>
                  CatalogPresentationUnit.fromJson(unit),
                _ => CatalogPresentationUnit.unidad,
              },
              expectedStock: _qty(i['expectedStock']),
              countedStock: _qtyOrNull(i['countedStock']),
              unitCost: (i['unitCost'] as num?)?.round(),
              appliedDelta: _qtyOrNull(i['appliedDelta']),
            ),
      ],
    );
  }
}
