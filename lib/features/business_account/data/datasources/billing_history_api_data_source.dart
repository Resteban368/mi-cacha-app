import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/billing_payment.dart';
import '../../domain/repositories/billing_history_repository.dart';

/// Historial de facturación en la API (`GET /business/account/payments`).
class BillingHistoryApiDataSource implements BillingHistoryRepository {
  const BillingHistoryApiDataSource(this._dio);

  static const _path = '/business/account/payments';

  final Dio _dio;

  @override
  Future<List<BillingPayment>> getPayments() async {
    final response = await apiCall(() => _dio.get<List<dynamic>>(_path));
    return [
      for (final item in response.data!) fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<InvoiceFile> downloadInvoice(BillingPayment payment) async {
    final response = await apiCall(
      () => _dio.get<List<int>>(
        '$_path/${payment.id}/invoice',
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    return InvoiceFile(
      name: 'comprobante-${payment.code}.pdf',
      bytes: Uint8List.fromList(response.data ?? const []),
    );
  }

  static BillingPayment fromJson(Map<String, dynamic> json) {
    DateTime date(String key) => DateTime.parse(json[key] as String).toLocal();
    return BillingPayment(
      id: json['id'] as String,
      number: json['number'] as int,
      paidAt: date('paidAt'),
      planName: json['planName'] as String,
      courts: json['courts'] as int?,
      months: json['months'] as int,
      periodStart: date('periodStart'),
      periodEnd: date('periodEnd'),
      discountTotal: json['discountTotal'] as int,
      amount: json['amount'] as int,
    );
  }
}
