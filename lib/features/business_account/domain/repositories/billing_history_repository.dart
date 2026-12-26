import '../entities/billing_payment.dart';

abstract interface class BillingHistoryRepository {
  /// Pagos del negocio, del más reciente al más antiguo.
  Future<List<BillingPayment>> getPayments();

  Future<InvoiceFile> downloadInvoice(BillingPayment payment);
}
