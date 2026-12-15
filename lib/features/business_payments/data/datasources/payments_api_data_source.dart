import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/session/active_cash_register.dart';
import '../../domain/entities/new_payment.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/payment_line.dart';
import '../../domain/entities/payments_report.dart';
import 'payments_data_source.dart';

/// Pagos del negocio en la API (`/business/payments`).
class PaymentsApiDataSource implements PaymentsDataSource {
  const PaymentsApiDataSource(this._dio, [this._register]);

  final Dio _dio;

  /// Caja con cajero que recibe los cobros (si el negocio usa varias).
  final ActiveCashRegister? _register;

  static const _path = '/business/payments';

  @override
  Future<List<Payment>> getPayments() async {
    final responses = await Future.wait([
      apiCall(() => _dio.get<List<dynamic>>(_path)),
      apiCall(() => _dio.get<List<dynamic>>('/business/coupon-payments')),
    ]);
    return [
      for (final item in responses[0].data ?? const [])
        fromJson(item as Map<String, dynamic>),
      for (final item in responses[1].data ?? const [])
        couponFromJson(item as Map<String, dynamic>),
    ]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
  }

  @override
  Future<Payment> updateStatus(
    String paymentId,
    PaymentStatus status, {
    String? rejectionReason,
  }) async {
    final response = await apiCall(
      () => switch (status) {
        PaymentStatus.approved => _dio.patch<Map<String, dynamic>>(
          '$_path/$paymentId/approve',
        ),
        PaymentStatus.rejected => _dio.patch<Map<String, dynamic>>(
          '$_path/$paymentId/reject',
          data: {'reason': rejectionReason ?? ''},
        ),
        PaymentStatus.pending ||
        PaymentStatus.refunded => throw ArgumentError.value(
          status,
          'status',
          'Un pago no puede volver a pendiente',
        ),
      },
    );
    return fromJson(response.data!);
  }

  @override
  Future<PaymentsReportFile> downloadReport(
    PaymentsReportRequest request,
  ) async {
    final response = await apiCall(
      () => _dio.get<List<int>>(
        '$_path/report',
        queryParameters: {
          'from': _day(request.from),
          'to': _day(request.to),
          'format': request.format.apiCode,
          if (request.methodCode != null) 'method': request.methodCode,
          if (request.customer != null && request.customer!.trim().isNotEmpty)
            'customer': request.customer!.trim(),
        },
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    final disposition = response.headers.value('content-disposition') ?? '';
    return PaymentsReportFile(
      name:
          RegExp(r'filename="?([^";]+)"?').firstMatch(disposition)?[1] ??
          'pagos.${request.format.apiCode}',
      bytes: Uint8List.fromList(response.data ?? const []),
      mimeType: request.format.mimeType,
    );
  }

  /// `2026-12-13`, el día tal como lo pide la API.
  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  Future<Payment> create(NewPayment payment) async {
    final reference = payment.reference?.trim();
    final note = payment.note?.trim();
    final lines = payment.lines;
    if (lines != null && lines.length > 1) return _createSplit(payment, lines);
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        _path,
        // La API rechaza campos que no conoce (p. ej. customerId): el
        // cliente queda ligado por la reserva.
        data: {
          'customerName': payment.customerName.trim(),
          'amount': payment.amount,
          'method': payment.method.apiCode,
          'concept': payment.concept.name.toUpperCase(),
          if (payment.reservationId != null &&
              payment.reservationId!.isNotEmpty)
            'reservationId': payment.reservationId,
          if (reference != null && reference.isNotEmpty) 'reference': reference,
          if (note != null && note.isNotEmpty) 'note': note,
          'registerId': ?_register?.id,
        },
      ),
    );
    return fromJson(response.data!);
  }

  static String? _nonEmpty(String? text) {
    final value = text?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  /// Pago repartido entre varios métodos: la API crea un pago por método.
  /// Se devuelve el primero con el monto total, para mostrar el resultado.
  Future<Payment> _createSplit(
    NewPayment payment,
    List<PaymentLine> lines,
  ) async {
    final note = payment.note?.trim();
    final response = await apiCall(
      () => _dio.post<List<dynamic>>(
        '$_path/split',
        data: {
          'customerName': payment.customerName.trim(),
          'concept': payment.concept.name.toUpperCase(),
          'lines': [
            for (final line in lines)
              {
                'method': line.method.apiCode,
                'amount': line.amount,
                'reference': ?_nonEmpty(line.reference),
              },
          ],
          if (payment.reservationId != null &&
              payment.reservationId!.isNotEmpty)
            'reservationId': payment.reservationId,
          if (note != null && note.isNotEmpty) 'note': note,
          'registerId': ?_register?.id,
        },
      ),
    );
    final created = [
      for (final item in response.data ?? const [])
        fromJson(item as Map<String, dynamic>),
    ];
    final first = created.first;
    return Payment(
      id: first.id,
      number: first.number,
      customerName: first.customerName,
      amount: PaymentLine.sum(lines),
      method: first.method,
      concept: first.concept,
      receivedAt: first.receivedAt,
      status: first.status,
      courtName: first.courtName,
      reservationStart: first.reservationStart,
      note: first.note,
      registeredByBusiness: first.registeredByBusiness,
      courtAmount: created.fold<int>(0, (sum, p) => sum + p.courtAmount),
      productsAmount: created.fold<int>(0, (sum, p) => sum + p.productsAmount),
      loyaltyStampCoupon: created
          .map((p) => p.loyaltyStampCoupon)
          .firstWhere((v) => v != null, orElse: () => null),
    );
  }

  /// Bono usado para pagar una reserva, como pago que no suma dinero. Uno
  /// anulado (reserva cancelada) queda como devuelto y sale de la lista.
  static Payment couponFromJson(Map<String, dynamic> json) {
    final reservationStart = json['reservationStart'] as String?;
    final amount = (json['amount'] as num).toInt();
    final percent = json['percent'] as num?;
    final courts = json['courts'] as num?;
    return Payment(
      id: json['id'] as String,
      customerName: json['customerName'] as String,
      amount: amount,
      method: PaymentMethod.cupon,
      concept: PaymentConcept.total,
      receivedAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      status: json['voidedAt'] == null
          ? PaymentStatus.approved
          : PaymentStatus.refunded,
      courtName: json['courtName'] as String?,
      reservationStart: reservationStart == null
          ? null
          : DateTime.parse(reservationStart).toLocal(),
      registeredByBusiness: true,
      couponDetail: [
        json['couponName'] as String,
        if (percent != null) '${percent.toInt()}%',
        if (courts != null)
          courts == 1 ? '1 cancha gratis' : '${courts.toInt()} canchas gratis',
        if ((json['balanceAfter'] as num) == 0)
          'Pago completo'
        else
          'Pago parcial',
      ].join(' · '),
      appliedBy: json['createdByName'] as String?,
    );
  }

  static Payment fromJson(Map<String, dynamic> json) {
    final reservationStart = json['reservationStart'] as String?;
    return Payment(
      id: json['id'] as String,
      number: (json['number'] as num?)?.toInt() ?? 0,
      customerName: json['customerName'] as String,
      amount: (json['amount'] as num).toInt(),
      method: PaymentMethod.fromApi('${json['method']}'),
      concept: switch (json['concept']) {
        'ANTICIPO' => PaymentConcept.anticipo,
        'SALDO' => PaymentConcept.saldo,
        'VENTA' => PaymentConcept.venta,
        _ => PaymentConcept.total,
      },
      receivedAt: DateTime.parse(json['receivedAt'] as String).toLocal(),
      status: switch (json['status']) {
        'APPROVED' => PaymentStatus.approved,
        'REJECTED' => PaymentStatus.rejected,
        'REFUNDED' => PaymentStatus.refunded,
        _ => PaymentStatus.pending,
      },
      courtName: json['courtName'] as String?,
      reservationStart: reservationStart == null
          ? null
          : DateTime.parse(reservationStart).toLocal(),
      reference: json['reference'] as String?,
      note: json['note'] as String?,
      rejectionReason: json['rejectionReason'] as String?,
      registeredByBusiness: json['registeredByBusiness'] as bool? ?? false,
      courtAmount: (json['courtAmount'] as num?)?.round(),
      productsAmount: (json['productsAmount'] as num? ?? 0).round(),
      loyaltyStampCoupon: json['loyaltyStampCoupon'] as String?,
    );
  }
}
