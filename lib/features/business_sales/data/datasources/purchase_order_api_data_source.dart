import 'package:dio/dio.dart';

import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/purchase_order.dart';
import '../../domain/repositories/purchase_order_repository.dart';
import 'inventory_api_data_source.dart';

/// Órdenes de compra del negocio en la API
/// (`/business/inventory/purchase-orders`).
class PurchaseOrderApiDataSource implements PurchaseOrderRepository {
  const PurchaseOrderApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/inventory/purchase-orders';

  @override
  Future<({List<PurchaseOrder> items, int total})> list({
    PurchaseOrderStatus? status,
    String? search,
    required int page,
    required int pageSize,
  }) async {
    final text = search?.trim();
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(
        _path,
        queryParameters: {
          'status': ?status?.apiCode,
          if (text != null && text.isNotEmpty) 'search': text,
          'page': page,
          'pageSize': pageSize,
        },
      ),
    );
    final json = response.data ?? const {};
    return (
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          orderFromJson(item as Map<String, dynamic>),
      ],
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<PurchaseOrder> detail(String id) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>('$_path/$id'),
    );
    return orderFromJson(response.data!);
  }

  Map<String, dynamic> _body(PurchaseOrderDraft draft) => {
    'supplierId': ?draft.supplierId,
    if (draft.expectedAt case final at?)
      'expectedAt': InventoryApiDataSource.dayParam(at),
    'note': ?draft.note,
    'items': [
      for (final line in draft.lines)
        {
          'productId': line.productId,
          'quantity': line.quantity,
          'unitCost': line.unitCost,
        },
    ],
  };

  @override
  Future<PurchaseOrder> create(PurchaseOrderDraft draft) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(_path, data: _body(draft)),
    );
    return orderFromJson(response.data!);
  }

  @override
  Future<PurchaseOrder> update(String id, PurchaseOrderDraft draft) async {
    final response = await apiCall(
      () => _dio.put<Map<String, dynamic>>('$_path/$id', data: _body(draft)),
    );
    return orderFromJson(response.data!);
  }

  @override
  Future<PurchaseOrder> receive(
    String id,
    List<ReceiveLine> lines, {
    String? note,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/$id/receive',
        data: {
          'items': [
            for (final line in lines)
              {
                'productId': line.productId,
                'quantity': line.quantity,
                'unitCost': ?line.unitCost,
              },
          ],
          'note': ?note,
        },
      ),
    );
    return orderFromJson(response.data!);
  }

  @override
  Future<PurchaseOrder> cancel(String id) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>('$_path/$id/cancel'),
    );
    return orderFromJson(response.data!);
  }

  @override
  Future<List<PurchaseSuggestion>> suggestions() async {
    final response = await apiCall(
      () => _dio.get<List<dynamic>>('$_path/suggestions'),
    );
    return [
      for (final item in response.data ?? const [])
        if (item case final Map<String, dynamic> i)
          PurchaseSuggestion(
            productId: i['productId'] as String? ?? '',
            productName: i['productName'] as String? ?? '',
            code: i['code'] as String?,
            unit: _unit(i['unit']),
            stock: _qty(i['stock']),
            minStock: _qty(i['minStock']),
            onOrder: _qty(i['onOrder']),
            suggestedQuantity: _qty(i['suggestedQuantity']),
            unitCost: (i['unitCost'] as num?)?.round(),
            supplierId: i['supplierId'] as String?,
            supplierName: i['supplierName'] as String?,
          ),
    ];
  }

  static double _qty(Object? value) => (value as num? ?? 0).toDouble();

  static int _int(Object? value) => (value as num? ?? 0).round();

  static CatalogPresentationUnit _unit(Object? json) => switch (json) {
    final Map<String, dynamic> unit => CatalogPresentationUnit.fromJson(unit),
    _ => CatalogPresentationUnit.unidad,
  };

  static PurchaseOrder orderFromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    return PurchaseOrder(
      id: json['id'] as String,
      number: _int(json['number']),
      status: PurchaseOrderStatus.fromApi(json['status'] as String?),
      supplierId: json['supplierId'] as String?,
      supplierName: json['supplierName'] as String?,
      note: json['note'] as String?,
      expectedAt: switch (json['expectedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
      createdByName: json['createdByName'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      closedAt: switch (json['closedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
      summary: PurchaseOrderSummary(
        lines: _int(summary['lines']),
        orderedUnits: _qty(summary['orderedUnits']),
        receivedUnits: _qty(summary['receivedUnits']),
        total: _int(summary['total']),
        receivedValue: _int(summary['receivedValue']),
      ),
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          if (item case final Map<String, dynamic> i)
            PurchaseOrderItem(
              productId: i['productId'] as String? ?? '',
              productName: i['productName'] as String? ?? '',
              code: i['code'] as String?,
              unit: _unit(i['unit']),
              quantity: _qty(i['quantity']),
              unitCost: _int(i['unitCost']),
              receivedQuantity: _qty(i['receivedQuantity']),
            ),
      ],
    );
  }
}
