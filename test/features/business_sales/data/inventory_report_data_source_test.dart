import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/features/business_sales/data/datasources/inventory_api_data_source.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory_report.dart';

/// Responde con bytes (un PDF) y el nombre del archivo en la cabecera.
class _BytesAdapter implements HttpClientAdapter {
  _BytesAdapter({this.status = 200, this.disposition});

  final int status;
  final String? disposition;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromBytes(
      [0x25, 0x50, 0x44, 0x46],
      status,
      headers: {
        if (disposition != null) 'content-disposition': [disposition!],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(HttpClientAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))
      ..httpClientAdapter = adapter;

void main() {
  test('descarga el informe con su nombre y sus bytes', () async {
    final adapter = _BytesAdapter(
      disposition:
          'attachment; filename="valoracion-inventario-golazo-2026-12-13.pdf"',
    );
    final source = InventoryApiDataSource(_dio(adapter));

    final file = await source.report(
      type: InventoryReportType.valuation,
      format: InventoryReportFormat.pdf,
      includeSalePrice: true,
    );

    final request = adapter.requests.single;
    expect(request.path, endsWith('/business/inventory/report'));
    expect(request.queryParameters, {
      'type': 'valuation',
      'format': 'pdf',
      'includeSalePrice': true,
    });
    expect(file.name, 'valoracion-inventario-golazo-2026-12-13.pdf');
    expect(file.bytes, [0x25, 0x50, 0x44, 0x46]);
    expect(file.mimeType, 'application/pdf');
  });

  test('el saldo no manda el precio de venta aunque se pida', () async {
    final adapter = _BytesAdapter();
    final source = InventoryApiDataSource(_dio(adapter));

    final file = await source.report(
      type: InventoryReportType.balance,
      format: InventoryReportFormat.xlsx,
      includeSalePrice: true,
    );

    expect(adapter.requests.single.queryParameters, {
      'type': 'balance',
      'format': 'xlsx',
    });
    // Sin cabecera, el nombre sale del formato.
    expect(file.name, 'inventario.xlsx');
    expect(file.mimeType, contains('spreadsheetml'));
  });

  test('un error de la API se traduce a ApiException', () async {
    final source = InventoryApiDataSource(_dio(_BytesAdapter(status: 403)));
    await expectLater(
      source.report(
        type: InventoryReportType.balance,
        format: InventoryReportFormat.pdf,
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiErrorKind.forbidden,
        ),
      ),
    );
  });
}
