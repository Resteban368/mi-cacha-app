import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/features/business_payments/data/datasources/payments_api_data_source.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payments_report.dart';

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
  test('descarga el informe con su nombre, sus bytes y los filtros', () async {
    final adapter = _BytesAdapter(
      disposition:
          'attachment; filename="pagos-golazo-2026-12-01_2026-12-13.xlsx"',
    );
    final source = PaymentsApiDataSource(_dio(adapter));

    final file = await source.downloadReport(
      PaymentsReportRequest(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 13),
        format: PaymentsReportFormat.xlsx,
        methodCode: 'NEQUI',
        customer: ' Camilo ',
      ),
    );

    expect(file.name, 'pagos-golazo-2026-12-01_2026-12-13.xlsx');
    expect(file.bytes, [0x25, 0x50, 0x44, 0x46]);
    expect(file.mimeType, PaymentsReportFormat.xlsx.mimeType);
    final request = adapter.requests.single;
    expect(request.path, endsWith('/business/payments/report'));
    expect(request.queryParameters, {
      'from': '2026-12-01',
      'to': '2026-12-13',
      'format': 'xlsx',
      'method': 'NEQUI',
      'customer': 'Camilo',
    });
  });

  test(
    'sin filtros no manda método ni cliente y usa un nombre por defecto',
    () async {
      final adapter = _BytesAdapter();
      final source = PaymentsApiDataSource(_dio(adapter));

      final file = await source.downloadReport(
        PaymentsReportRequest(
          from: DateTime(2026, 12, 9),
          to: DateTime(2026, 12, 9),
          format: PaymentsReportFormat.pdf,
          customer: '  ',
        ),
      );

      expect(file.name, 'pagos.pdf');
      expect(adapter.requests.single.queryParameters, {
        'from': '2026-12-09',
        'to': '2026-12-09',
        'format': 'pdf',
      });
    },
  );

  test('si la API responde 400 lanza ApiException', () async {
    final source = PaymentsApiDataSource(_dio(_BytesAdapter(status: 400)));

    expect(
      () => source.downloadReport(
        PaymentsReportRequest(
          from: DateTime(2026, 12, 9),
          to: DateTime(2026, 12, 9),
          format: PaymentsReportFormat.pdf,
        ),
      ),
      throwsA(isA<ApiException>()),
    );
  });
}
