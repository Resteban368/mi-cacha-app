import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/billing_payment.dart';
import '../../domain/repositories/billing_history_repository.dart';

class BillingHistoryState {
  const BillingHistoryState({
    this.payments,
    this.failed = false,
    this.downloadingId,
  });

  /// `null` mientras carga.
  final List<BillingPayment>? payments;
  final bool failed;

  /// Pago cuyo comprobante se está descargando.
  final String? downloadingId;
}

class BillingHistoryCubit extends Cubit<BillingHistoryState> {
  BillingHistoryCubit(this._repository) : super(const BillingHistoryState());

  final BillingHistoryRepository _repository;

  Future<void> load() async {
    emit(const BillingHistoryState());
    try {
      final payments = await _repository.getPayments();
      if (!isClosed) emit(BillingHistoryState(payments: payments));
    } on ApiException {
      if (!isClosed) emit(const BillingHistoryState(failed: true));
    }
  }

  /// `null` si no se pudo descargar o ya hay otra descarga en curso.
  Future<InvoiceFile?> download(BillingPayment payment) async {
    if (state.downloadingId != null) return null;
    final payments = state.payments;
    emit(BillingHistoryState(payments: payments, downloadingId: payment.id));
    try {
      return await _repository.downloadInvoice(payment);
    } on ApiException {
      return null;
    } finally {
      if (!isClosed) emit(BillingHistoryState(payments: payments));
    }
  }
}
