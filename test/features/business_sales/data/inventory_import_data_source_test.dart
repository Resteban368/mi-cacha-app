import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/inventory_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory_import.dart';

/// Responde lo que se le indique y guarda las peticiones.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.body, {this.status = 200, this.headers = const {}});

  final Object body;
  final int status;
  final Map<String, List<String>> headers;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (body is List<int>) {
      return ResponseBody.fromBytes(
        body as List<int>,
        status,
        headers: headers,
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(HttpClientAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))
      ..httpClientAdapter = adapter;

final _file = InventoryImportFile(
  name: 'productos.xlsx',
  bytes: Uint8List.fromList([0x50, 0x4b, 1, 2]),
);

void main() {
  test('descarga la plantilla con su nombre', () async {
    final adapter = _Adapter(
      [0x50, 0x4b],
      headers: {
        'content-disposition': [
          'attachment; filename="plantilla-inventario-mi-cancha.xlsx"',
        ],
      },
    );
    final file = await InventoryApiDataSource(_dio(adapter)).importTemplate();

    expect(
      adapter.requests.single.path,
      endsWith('/business/inventory/import/template'),
    );
    expect(file.name, 'plantilla-inventario-mi-cancha.xlsx');
    expect(file.bytes, [0x50, 0x4b]);
    expect(file.mimeType, contains('spreadsheetml'));
  });

  test(
    'la revisión manda el Excel en el campo file y lee el resultado',
    () async {
      final adapter = _Adapter({
        'valid': false,
        'totalRows': 3,
        'errorCount': 2,
        'withStock': 1,
        'totalCost': 22500.0,
        'items': [
          {
            'row': 2,
            'code': 'HIE-5',
            'name': 'Hielo',
            'category': 'OTRO',
            'unit': 'kg',
            'price': 3000,
            'cost': 1800,
            'quantity': 12.5,
            'minStock': null,
          },
          {
            'row': 3,
            'code': 'P-0002',
            'name': 'Petos',
            'unit': 'und',
            'price': 5000,
            'cost': null,
            'quantity': null,
            'minStock': null,
          },
        ],
        'errors': [
          {
            'row': 4,
            'column': 'Nombre',
            'message': 'Ya tienes un producto llamado "Agua".',
          },
          {'row': 0, 'column': null, 'message': 'General'},
        ],
      });
      final preview = await InventoryApiDataSource(
        _dio(adapter),
      ).previewImport(_file);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/business/inventory/import/preview'));
      final form = request.data as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'productos.xlsx');

      expect(preview.valid, isFalse);
      expect(preview.totalRows, 3);
      expect(preview.errorCount, 2);
      expect(preview.totalCost, 22500);
      expect(preview.items.first.quantity, 12.5);
      expect(preview.items.first.unit, 'kg');
      expect(preview.items.last.quantity, isNull);
      expect(preview.items.last.cost, isNull);
      expect(preview.errors.first.column, 'Nombre');
      expect(preview.errors.last.row, 0);
    },
  );

  test('una revisión sin errores es válida', () async {
    final adapter = _Adapter({
      'valid': true,
      'totalRows': 1,
      'errorCount': 0,
      'withStock': 0,
      'totalCost': 0,
      'items': [
        {'row': 2, 'code': 'P-1', 'name': 'Petos', 'unit': 'und', 'price': 1},
      ],
      'errors': <Object>[],
    });
    final preview = await InventoryApiDataSource(
      _dio(adapter),
    ).previewImport(_file);
    expect(preview.valid, isTrue);
  });

  test('confirmar crea los productos', () async {
    final adapter = _Adapter({'created': 3, 'entries': 2, 'totalCost': 51300});
    final result = await InventoryApiDataSource(
      _dio(adapter),
    ).commitImport(_file);

    expect(
      adapter.requests.single.path,
      endsWith('/business/inventory/import'),
    );
    expect(result.created, 3);
    expect(result.entries, 2);
    expect(result.totalCost, 51300);
  });

  test('un error de la API se traduce a ApiException', () async {
    final source = InventoryApiDataSource(
      _dio(_Adapter({'message': 'No'}, status: 403)),
    );
    await expectLater(source.commitImport(_file), throwsA(isA<ApiException>()));
  });
}
