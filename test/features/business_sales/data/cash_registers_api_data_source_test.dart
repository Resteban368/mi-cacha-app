import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/session/active_cash_register.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/cash_registers_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/employees_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/inventory_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/sales_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_shift.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/new_sale.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';

import '../../../helpers/api_dio.dart';
import '../../../helpers/fake_http_adapter.dart';

Object? _body(Object? data) => data is String ? jsonDecode(data) : data;

Map<String, Object?> shiftJson({bool closed = false}) => {
  'id': 'sh-1',
  'sessionId': 'ses-1',
  'registerId': 'reg-1',
  'registerName': 'Caja 1',
  'employeeName': 'Carlos',
  'openingCash': 50000,
  'openedAt': '2026-12-10T13:00:00.000Z',
  'closedAt': closed ? '2026-12-10T20:00:00.000Z' : null,
  'closeType': closed ? 'PARCIAL' : null,
  'note': null,
  'methods': [
    {'code': 'EFECTIVO', 'name': 'Efectivo', 'count': 2, 'amount': 12000},
  ],
  'collected': 12000,
  'expectedCash': 62000,
  'countedCash': closed ? 61000 : null,
  'difference': closed ? -1000 : null,
  'expenses': <Object?>[],
  'expensesTotal': 0,
  'cashExpensesTotal': 0,
  'movements': [
    {
      'id': 'mv-1',
      'type': 'RETIRO',
      'amount': 10000,
      'reason': 'Consignación',
      'createdAt': '2026-12-10T15:00:00.000Z',
      'createdByName': 'Carlos',
      'voidedAt': null,
      'voidReason': null,
    },
  ],
  'cashInTotal': 0,
  'cashOutTotal': 10000,
};

const _who = (documentId: ' 1234567 ', pin: '2468');

void main() {
  late FakeHttpAdapter adapter;
  late CashRegistersApiDataSource source;

  setUp(() {
    adapter = FakeHttpAdapter((_) => (200, shiftJson()));
    source = CashRegistersApiDataSource(apiDio(adapter));
  });

  group('cajas con cajero', () {
    test('lista de cajas', () async {
      adapter.handler = (_) => (
        200,
        [
          {'id': 'reg-1', 'name': 'Caja 1', 'isActive': true, 'open': true},
          {'id': 'reg-2', 'name': 'Barra', 'isActive': false, 'open': false},
        ],
      );
      final registers = await source.registers();
      expect(registers.map((r) => r.name), ['Caja 1', 'Barra']);
      expect(registers.first.open, isTrue);
      expect(registers.last.isActive, isFalse);
    });

    test('turno en curso con cobros y movimientos', () async {
      adapter.handler = (_) => (
        200,
        {
          'register': {
            'id': 'reg-1',
            'name': 'Caja 1',
            'isActive': true,
            'open': true,
          },
          'activeShift': shiftJson(),
          'waitingForPickup': false,
        },
      );
      final current = await source.current('reg-1');
      expect(adapter.requests.last.path, endsWith('/reg-1/current'));
      final shift = current.activeShift!;
      expect(shift.employeeName, 'Carlos');
      expect(shift.cashCollected, 12000);
      expect(shift.movements.single.type, CashMovementType.retiro);
      expect(current.canCharge, isTrue);
    });

    test('esperando relevo: sin turno', () async {
      adapter.handler = (_) => (
        200,
        {
          'register': {'id': 'reg-1', 'name': 'Caja 1', 'open': true},
          'activeShift': null,
          'waitingForPickup': true,
        },
      );
      final current = await source.current('reg-1');
      expect(current.activeShift, isNull);
      expect(current.waitingForPickup, isTrue);
      expect(current.canCharge, isFalse);
    });

    test('abrir envía cédula, PIN, caja y base', () async {
      await source.openShift(
        registerId: 'reg-1',
        credentials: _who,
        openingCash: 50000,
        note: '  ',
      );
      expect(adapter.requests.last.path, endsWith('/shifts/open'));
      expect(_body(adapter.requests.last.data), {
        'documentId': '1234567',
        'pin': '2468',
        'registerId': 'reg-1',
        'openingCash': 50000,
      });
    });

    test('retomar un turno no envía base', () async {
      await source.openShift(registerId: 'reg-1', credentials: _who);
      expect(
        (_body(adapter.requests.last.data)! as Map).containsKey('openingCash'),
        isFalse,
      );
    });

    test('entregar turno envía el tipo de cierre', () async {
      adapter.handler = (_) => (200, shiftJson(closed: true));
      final closed = await source.closeShift(
        registerId: 'reg-1',
        credentials: _who,
        countedCash: 61000,
        closeType: CashShiftCloseType.parcial,
        note: 'Relevo',
      );
      expect(_body(adapter.requests.last.data), {
        'documentId': '1234567',
        'pin': '2468',
        'registerId': 'reg-1',
        'countedCash': 61000,
        'closeType': 'PARCIAL',
        'note': 'Relevo',
      });
      expect(closed.closeType, CashShiftCloseType.parcial);
      expect(closed.difference, -1000);
      expect(closed.isOpen, isFalse);
    });

    test('cierre final se envía como FINAL', () async {
      await source.closeShift(
        registerId: 'reg-1',
        credentials: _who,
        countedCash: 0,
        closeType: CashShiftCloseType.total,
      );
      expect((_body(adapter.requests.last.data)! as Map)['closeType'], 'FINAL');
    });

    test('historial por caja con sus turnos', () async {
      adapter.handler = (_) => (
        200,
        {
          'items': [
            {
              'id': 'ses-1',
              'registerId': 'reg-1',
              'registerName': 'Caja 1',
              'openedAt': '2026-12-10T13:00:00.000Z',
              'closedAt': '2026-12-10T23:00:00.000Z',
              'shifts': [shiftJson(closed: true)],
            },
          ],
          'total': 1,
          'page': 1,
          'pageSize': 20,
        },
      );
      final page = await source.history(
        registerId: 'reg-1',
        page: 1,
        pageSize: 20,
      );
      expect(adapter.requests.last.queryParameters, {
        'registerId': 'reg-1',
        'page': 1,
        'pageSize': 20,
      });
      expect(page.total, 1);
      expect(page.items.single.shifts.single.employeeName, 'Carlos');
      expect(page.items.single.difference, -1000);
    });

    test('movimiento con PIN', () async {
      adapter.handler = (_) => (
        200,
        (shiftJson()['movements']! as List).single as Map<String, dynamic>,
      );
      await source.addMovement(
        registerId: 'reg-1',
        credentials: _who,
        type: CashMovementType.ingreso,
        amount: 20000,
        reason: ' Monedas ',
      );
      expect(_body(adapter.requests.last.data), {
        'documentId': '1234567',
        'pin': '2468',
        'registerId': 'reg-1',
        'type': 'INGRESO',
        'amount': 20000,
        'reason': 'Monedas',
      });
    });
  });

  group('cajeros', () {
    test('crear y editar envían solo lo necesario', () async {
      final employees = EmployeesApiDataSource(apiDio(adapter));
      adapter.handler = (_) => (
        200,
        {
          'id': 'e-1',
          'name': 'Carlos',
          'documentId': '1234567',
          'isActive': true,
        },
      );
      await employees.create(
        name: ' Carlos ',
        documentId: '1234567',
        pin: '2468',
      );
      expect(_body(adapter.requests.last.data), {
        'name': 'Carlos',
        'documentId': '1234567',
        'pin': '2468',
      });
      await employees.update('e-1', isActive: false);
      expect(adapter.requests.last.method, 'PATCH');
      expect(_body(adapter.requests.last.data), {'isActive': false});
    });
  });

  group('cobros a la caja elegida', () {
    const sale = NewSale(quantities: {'p-1': 1}, paymentMethod: 'EFECTIVO');

    test('envía registerId solo si hay caja elegida', () async {
      final active = ActiveCashRegister();
      final sales = SalesApiDataSource(apiDio(adapter), active);
      adapter.handler = (_) => (400, {'message': 'fin'});
      await expectLater(sales.createSale(sale), throwsA(anything));
      expect(
        ((_body(adapter.requests.last.data)! as Map)['payment'] as Map)
            .containsKey('registerId'),
        isFalse,
      );
      active.id = 'reg-2';
      await expectLater(sales.createSale(sale), throwsA(anything));
      expect(
        ((_body(adapter.requests.last.data)! as Map)['payment']
            as Map)['registerId'],
        'reg-2',
      );
    });
  });

  group('valoración y variación del inventario', () {
    test('valoración por categoría', () async {
      final inventory = InventoryApiDataSource(apiDio(adapter));
      adapter.handler = (_) => (
        200,
        {
          'categories': [
            {
              'category': 'AGUA',
              'costValue': 24000,
              'saleValue': 48000,
              'items': [
                {
                  'productId': 'p-1',
                  'productName': 'Agua',
                  'category': 'AGUA',
                  'stock': 24,
                  'avgCost': 1000,
                  'costValue': 24000,
                  'price': 2000,
                  'saleValue': 48000,
                },
                {
                  'productId': 'p-2',
                  'productName': 'Agua con gas',
                  'category': 'AGUA',
                  'stock': 0,
                  'avgCost': null,
                  'costValue': 0,
                  'price': 2500,
                  'saleValue': 0,
                },
              ],
            },
          ],
          'totalCostValue': 24000,
          'totalSaleValue': 48000,
        },
      );
      final valuation = await inventory.valuation();
      expect(adapter.requests.last.path, endsWith('/inventory/valuation'));
      expect(valuation.expectedMargin, 24000);
      expect(valuation.withoutCost, 1);
      expect(valuation.categories.single.category, ProductCategory.agua);
    });

    test('variación envía el rango como días', () async {
      final inventory = InventoryApiDataSource(apiDio(adapter));
      adapter.handler = (_) => (
        200,
        {
          'from': '2026-12-01',
          'to': '2026-12-10',
          'items': [
            {
              'productId': 'p-1',
              'productName': 'Agua',
              'category': 'AGUA',
              'initialStock': 10,
              'entries': 24,
              'sales': 8,
              'adjustments': -1,
              'cancellations': 1,
              'finalStock': 26,
            },
          ],
        },
      );
      final variation = await inventory.variation(
        from: DateTime(2026, 12, 1, 15),
        to: DateTime(2026, 12, 10),
      );
      expect(adapter.requests.last.queryParameters, {
        'from': '2026-12-01',
        'to': '2026-12-10',
      });
      final item = variation.items.single;
      expect(item.finalStock, 26);
      expect(item.adjustments, -1);
      expect(item.moved, isTrue);
    });
  });
}
