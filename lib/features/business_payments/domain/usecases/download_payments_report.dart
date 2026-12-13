import '../../../../core/usecase/usecase.dart';
import '../entities/payments_report.dart';
import '../repositories/payments_repository.dart';

/// Descarga el informe de pagos (PDF o Excel) de un día o un rango.
class DownloadPaymentsReport
    implements UseCase<PaymentsReportFile, PaymentsReportRequest> {
  const DownloadPaymentsReport(this._repository);

  final PaymentsRepository _repository;

  @override
  Future<PaymentsReportFile> call(PaymentsReportRequest params) =>
      _repository.downloadReport(params);
}
