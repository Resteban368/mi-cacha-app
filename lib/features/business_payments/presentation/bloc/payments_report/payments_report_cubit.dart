import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/network/api_exception.dart';
import '../../../domain/entities/payments_report.dart';
import '../../../domain/usecases/download_payments_report.dart';

enum PaymentsReportStatus { idle, downloading, failure }

final class PaymentsReportState extends Equatable {
  const PaymentsReportState({
    this.status = PaymentsReportStatus.idle,
    this.message,
  });

  final PaymentsReportStatus status;

  /// Error para mostrar si la descarga falló.
  final String? message;

  @override
  List<Object?> get props => [status, message];
}

/// Descarga del informe de pagos (PDF o Excel) de un día o un rango.
class PaymentsReportCubit extends Cubit<PaymentsReportState> {
  PaymentsReportCubit({required DownloadPaymentsReport downloadReport})
    : _download = downloadReport,
      super(const PaymentsReportState());

  final DownloadPaymentsReport _download;

  /// El archivo, o `null` si falló (el motivo queda en [state]).
  Future<PaymentsReportFile?> download(PaymentsReportRequest request) async {
    if (state.status == PaymentsReportStatus.downloading) return null;
    emit(const PaymentsReportState(status: PaymentsReportStatus.downloading));
    try {
      final file = await _download(request);
      if (isClosed) return null;
      emit(const PaymentsReportState());
      return file;
    } catch (error) {
      if (isClosed) return null;
      emit(
        PaymentsReportState(
          status: PaymentsReportStatus.failure,
          message: _messageOf(error),
        ),
      );
      return null;
    }
  }

  static String _messageOf(Object error) {
    const fallback = 'No se pudo generar el informe. Intenta de nuevo.';
    if (error is! ApiException) return fallback;
    return switch (error.kind) {
      ApiErrorKind.network =>
        'Sin conexión. Revisa tu internet e intenta de nuevo.',
      ApiErrorKind.badRequest ||
      ApiErrorKind.forbidden ||
      ApiErrorKind.notFound => error.message ?? fallback,
      _ => fallback,
    };
  }
}
