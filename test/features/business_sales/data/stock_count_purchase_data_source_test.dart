import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/inventory_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/purchase_order_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/stock_count_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/purchase_order.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/stock_count.dart';

import '../../../helpers/api_dio.dart';
import '../../../helpers/fake_http_adapter.dart';

Object? _body(Object? data) => data is String ? jsonDecode(data) : data;

const _unit = {
  'id': 'u1',
  'code': 'KILOGRAMO',
  'name': 'Kilogramo',
  'abbreviation': 'kg',
};

void main() {
  late FakeHttpAdapter adapter;

  setUp(() => adapter = FakeHttpAdapter((_) => (200, const {})));

  group('ajuste con motivo', () {
    test('envía reasonType y lee el motivo del movimiento', () async {
      adapter.handler = (_) => (
        201,
        {
          'id': 'mv-1',
          'productId': 'p-agua',
          'productName': 'Agua',
          'type': 'AJUSTE',
          'reason': 'ROTURA',
          'quantity': -2,
          'stockAfter': 18,
          'createdAt': '2026-12-18T14:00:00.000Z',
        },
      );
      final movement = await InventoryApiDataSource(apiDio(adapter)).adjust(
        productId: 'p-agua',
        stock: 18,
        reason: ' Se cayó la caja ',
        reasonType: StockAdjustmentReason.rotura,
      );
      expect(_body(adapter.requests.single.data), {
        'productId': 'p-agua',
        'stock': 18,
        'reason': 'Se cayó la caja',
        'reasonType': 'ROTURA',
      });
      expect(movement.reason, StockAdjustmentReason.rotura);
    });

    test('un ajuste antiguo no trae motivo', () {
      final movement = InventoryApiDataSource.movementFromJson({
        'id': 'mv-0',
        'type': 'AJUSTE',
        'reason': null,
        'createdAt': '2026-10-01T14:00:00.000Z',
      });
      expect(movement.reason, isNull);
    });
  });

  group('StockCountApiDataSource', () {
    const countJson = {
      'id': 'c1',
      'status': 'ABIERTO',
      'name': 'Diciembre',
      'note': null,
      'createdByName': 'Esteban',
      'createdAt': '2026-12-18T14:00:00.000Z',
      'closedAt': null,
      'closedByName': null,
      'summary': {
        'products': 2,
        'counted': 1,
        'pending': 1,
        'withDifference': 1,
        'shortageValue': 2000,
        'surplusValue': 0,
      },
      'items': [
        {
          'productId': 'a',
          'productName': 'Hielo',
          'code': 'P-0001',
          'unit': _unit,
          'expectedStock': 10.5,
          'countedStock': 8.5,
          'difference': -2,
          'unitCost': 1000,
          'differenceValue': -2000,
          'appliedDelta': null,
        },
        {
          'productId': 'b',
          'productName': 'Agua',
          'unit': _unit,
          'expectedStock': 4,
          'countedStock': null,
          'difference': null,
          'unitCost': null,
          'differenceValue': null,
          'appliedDelta': null,
        },
      ],
    };

    test('lee el conteo con sus productos y totales', () async {
      adapter.handler = (_) => (200, countJson);
      final count = await StockCountApiDataSource(apiDio(adapter)).detail('c1');
      expect(adapter.requests.single.path, '/business/inventory/counts/c1');
      expect(count.status, StockCountStatus.abierto);
      expect(count.isOpen, isTrue);
      expect(count.summary.pending, 1);
      expect(count.summary.shortageValue, 2000);
      expect(count.items.first.expectedStock, 10.5);
      expect(count.items.first.countedStock, 8.5);
      expect(count.items.first.unit.abbreviation, 'kg');
      expect(count.items.last.isCounted, isFalse);
    });

    test('guardar manda cada producto con su contado (o null)', () async {
      adapter.handler = (_) => (200, countJson);
      await StockCountApiDataSource(apiDio(adapter)).save('c1', const [
        (productId: 'a', countedStock: 8.5),
        (productId: 'b', countedStock: null),
      ]);
      final request = adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/business/inventory/counts/c1/items');
      expect(_body(request.data), {
        'items': [
          {'productId': 'a', 'countedStock': 8.5},
          {'productId': 'b', 'countedStock': null},
        ],
      });
    });

    test('aprobar manda el motivo', () async {
      adapter.handler = (_) => (201, countJson);
      await StockCountApiDataSource(
        apiDio(adapter),
      ).approve('c1', StockAdjustmentReason.conteo);
      expect(
        adapter.requests.single.path,
        '/business/inventory/counts/c1/approve',
      );
      expect(_body(adapter.requests.single.data), {'reasonType': 'CONTEO'});
    });

    test('iniciar solo manda lo que tiene valor y el listado filtra', () async {
      adapter.handler = (_) => (201, countJson);
      final source = StockCountApiDataSource(apiDio(adapter));
      await source.start(name: 'Diciembre');
      expect(_body(adapter.requests.single.data), {'name': 'Diciembre'});

      adapter.handler = (_) => (
        200,
        {
          'items': [countJson],
          'total': 1,
        },
      );
      final page = await source.list(
        status: StockCountStatus.aprobado,
        page: 1,
        pageSize: 50,
      );
      expect(adapter.requests.last.queryParameters, {
        'status': 'APROBADO',
        'page': 1,
        'pageSize': 50,
      });
      expect(page.total, 1);
      expect(page.items.single.name, 'Diciembre');
    });
  });

  group('PurchaseOrderApiDataSource', () {
    const orderJson = {
      'id': 'o1',
      'number': 7,
      'status': 'PARCIAL',
      'supplierId': 'sup-1',
      'supplierName': 'Distribuidora',
      'note': null,
      'expectedAt': '2026-12-24T05:00:00.000Z',
      'createdByName': 'Esteban',
      'createdAt': '2026-12-18T14:00:00.000Z',
      'closedAt': null,
      'summary': {
        'lines': 1,
        'orderedUnits': 10,
        'receivedUnits': 4,
        'total': 20000,
        'receivedValue': 8000,
      },
      'items': [
        {
          'productId': 'a',
          'productName': 'Agua',
          'code': null,
          'unit': _unit,
          'quantity': 10,
          'unitCost': 2000,
          'receivedQuantity': 4,
          'pendingQuantity': 6,
          'lineTotal': 20000,
        },
      ],
    };

    test('lee la orden con lo recibido y lo pendiente', () async {
      adapter.handler = (_) => (200, orderJson);
      final order = await PurchaseOrderApiDataSource(
        apiDio(adapter),
      ).detail('o1');
      expect(order.number, 7);
      expect(order.status, PurchaseOrderStatus.parcial);
      expect(order.isOpen, isTrue);
      expect(order.isEditable, isFalse);
      expect(order.summary.receivedValue, 8000);
      final item = order.items.single;
      expect(item.pendingQuantity, 6);
      expect(item.lineTotal, 20000);
    });

    test('crear manda proveedor, fecha del día y líneas', () async {
      adapter.handler = (_) => (201, orderJson);
      await PurchaseOrderApiDataSource(apiDio(adapter)).create((
        supplierId: 'sup-1',
        expectedAt: DateTime(2026, 12, 24),
        note: null,
        lines: const [(productId: 'a', quantity: 10.5, unitCost: 2000)],
      ));
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(_body(request.data), {
        'supplierId': 'sup-1',
        'expectedAt': '2026-12-24',
        'items': [
          {'productId': 'a', 'quantity': 10.5, 'unitCost': 2000},
        ],
      });
    });

    test('editar usa PUT sobre la orden', () async {
      adapter.handler = (_) => (200, orderJson);
      await PurchaseOrderApiDataSource(apiDio(adapter)).update('o1', (
        supplierId: null,
        expectedAt: null,
        note: 'Urgente',
        lines: const [(productId: 'a', quantity: 1, unitCost: 0)],
      ));
      expect(adapter.requests.single.method, 'PUT');
      expect(
        adapter.requests.single.path,
        '/business/inventory/purchase-orders/o1',
      );
    });

    test('recibir manda el costo solo si cambió', () async {
      adapter.handler = (_) => (201, orderJson);
      await PurchaseOrderApiDataSource(apiDio(adapter)).receive('o1', const [
        (productId: 'a', quantity: 6, unitCost: null),
        (productId: 'b', quantity: 2, unitCost: 2400),
      ], note: 'Factura 123');
      expect(_body(adapter.requests.single.data), {
        'items': [
          {'productId': 'a', 'quantity': 6},
          {'productId': 'b', 'quantity': 2, 'unitCost': 2400},
        ],
        'note': 'Factura 123',
      });
    });

    test('lee las sugerencias de pedido', () async {
      adapter.handler = (_) => (
        200,
        [
          {
            'productId': 'a',
            'productName': 'Agua',
            'code': 'P-1',
            'unit': _unit,
            'stock': 2,
            'minStock': 10,
            'onOrder': 0,
            'suggestedQuantity': 18,
            'unitCost': 1500,
            'supplierId': 'sup-1',
            'supplierName': 'Dist. B',
          },
        ],
      );
      final suggestions = await PurchaseOrderApiDataSource(
        apiDio(adapter),
      ).suggestions();
      expect(
        adapter.requests.single.path,
        '/business/inventory/purchase-orders/suggestions',
      );
      expect(suggestions.single.suggestedQuantity, 18);
      expect(suggestions.single.supplierName, 'Dist. B');
    });
  });
}
