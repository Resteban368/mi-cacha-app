import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/billing_payment.dart';
import '../bloc/billing_history_cubit.dart';
import '../widgets/account_card.dart';

/// Pagos hechos a Mi Cancha, cada uno con su comprobante en PDF.
class BillingHistoryPage extends StatelessWidget {
  const BillingHistoryPage({super.key, this.share = _share});

  /// Entrega el PDF al usuario (por defecto, el menú de compartir).
  /// Inyectable para probar sin plugins.
  final Future<void> Function(InvoiceFile file) share;

  static Future<void> _share(InvoiceFile file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            file.bytes,
            mimeType: 'application/pdf',
            name: file.name,
          ),
        ],
        fileNameOverrides: [file.name],
        title: file.name,
      ),
    );
  }

  Future<void> _download(BuildContext context, BillingPayment payment) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await context.read<BillingHistoryCubit>().download(payment);
    if (file == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No pudimos descargar el comprobante')),
      );
      return;
    }
    await share(file);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de facturación')),
      body: BlocBuilder<BillingHistoryCubit, BillingHistoryState>(
        builder: (context, state) {
          if (state.failed) {
            return _Message(
              icon: Icons.cloud_off_outlined,
              text: 'No pudimos cargar tus pagos',
              onRetry: context.read<BillingHistoryCubit>().load,
            );
          }
          final payments = state.payments;
          if (payments == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (payments.isEmpty) {
            return const _Message(
              icon: Icons.receipt_long,
              text: 'Aún no tienes pagos registrados',
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: payments.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => _PaymentCard(
                  payment: payments[i],
                  downloading: state.downloadingId == payments[i].id,
                  onDownload: () => _download(context, payments[i]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.downloading,
    required this.onDownload,
  });

  final BillingPayment payment;
  final bool downloading;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.bodySm.copyWith(
      color: AppColors.onSurfaceVariant,
    );
    final months = payment.months == 1 ? '1 mes' : '${payment.months} meses';
    return AccountCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  payment.code,
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              Text(
                AppFormatters.cop(payment.amount),
                style: AppTypography.headlineSm.copyWith(
                  color: AppColors.brandTeal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Pagado el ${AppFormatters.mediumDate(payment.paidAt)}',
            style: muted,
          ),
          Text('${payment.planName} · $months', style: muted),
          Text(
            'Cubre del ${AppFormatters.mediumDate(payment.periodStart)} '
            'al ${AppFormatters.mediumDate(payment.periodEnd)}',
            style: muted,
          ),
          if (payment.discountTotal > 0)
            Text(
              'Descuento: ${AppFormatters.cop(payment.discountTotal)}',
              style: muted.copyWith(color: AppColors.brandTeal),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: downloading ? null : onDownload,
            icon: downloading
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Comprobante PDF'),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.brandTeal),
          const SizedBox(height: 12),
          Text(
            text,
            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ],
      ),
    );
  }
}
