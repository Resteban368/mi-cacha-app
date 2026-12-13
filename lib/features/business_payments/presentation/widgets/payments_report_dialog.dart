import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/clock.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/payments_report.dart';
import '../bloc/payments_report/payments_report_cubit.dart';
import 'payment_styles.dart';

/// Elige el día o rango, los filtros y el formato del informe de pagos; lo
/// descarga y abre el menú de compartir del teléfono para guardarlo o enviarlo.
Future<void> showPaymentsReportDialog(
  BuildContext context, {
  Clock clock = const Clock(),
}) => showDialog<void>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => sl<PaymentsReportCubit>(),
    child: PaymentsReportDialog(clock: clock),
  ),
);

enum _Period { today, yesterday, range }

class PaymentsReportDialog extends StatefulWidget {
  const PaymentsReportDialog({
    super.key,
    this.clock = const Clock(),
    this.share = _share,
  });

  final Clock clock;

  /// Entrega el archivo descargado al usuario (por defecto, el menú de
  /// compartir). Inyectable para probar sin plugins.
  final Future<void> Function(PaymentsReportFile file) share;

  static Future<void> _share(PaymentsReportFile file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(file.bytes, mimeType: file.mimeType, name: file.name),
        ],
        fileNameOverrides: [file.name],
        title: file.name,
      ),
    );
  }

  @override
  State<PaymentsReportDialog> createState() => _PaymentsReportDialogState();
}

class _PaymentsReportDialogState extends State<PaymentsReportDialog> {
  var _period = _Period.today;
  late DateTime _from = _today;
  late DateTime _to = _today;
  var _format = PaymentsReportFormat.pdf;
  PaymentMethod? _method;
  final _customer = TextEditingController();
  String? _shareError;

  DateTime get _today {
    final now = widget.clock.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _customer.dispose();
    super.dispose();
  }

  void _pick(_Period period) {
    setState(() {
      _period = period;
      switch (period) {
        case _Period.today:
          _from = _to = _today;
        case _Period.yesterday:
          _from = _to = _today.subtract(const Duration(days: 1));
        case _Period.range:
          break;
      }
    });
  }

  Future<void> _chooseDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: _today,
      helpText: isFrom ? 'Desde' : 'Hasta',
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  Future<void> _download() async {
    setState(() => _shareError = null);
    final file = await context.read<PaymentsReportCubit>().download(
      PaymentsReportRequest(
        from: _from,
        to: _to,
        format: _format,
        methodCode: _method?.apiCode,
        customer: _customer.text.trim().isEmpty ? null : _customer.text.trim(),
      ),
    );
    if (file == null || !mounted) return;
    try {
      await widget.share(file);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(
          () => _shareError = 'No se pudo abrir el archivo. Intenta de nuevo.',
        );
      }
    }
  }

  String _label(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PaymentsReportCubit>().state;
    final busy = state.status == PaymentsReportStatus.downloading;
    final error = _shareError ?? state.message;
    final labelStyle = AppTypography.labelSm.copyWith(
      color: AppColors.slate500,
      fontWeight: FontWeight.w700,
    );
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Informe de pagos'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Periodo', style: labelStyle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final (period, label) in [
                  (_Period.today, 'Hoy'),
                  (_Period.yesterday, 'Ayer'),
                  (_Period.range, 'Otra fecha o rango'),
                ])
                  ChoiceChip(
                    key: Key('payments-report-period-${period.name}'),
                    label: Text(label),
                    selected: _period == period,
                    onSelected: busy ? null : (_) => _pick(period),
                  ),
              ],
            ),
            if (_period == _Period.range) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('payments-report-from'),
                      onPressed: busy ? null : () => _chooseDate(isFrom: true),
                      icon: const Icon(Icons.event_rounded, size: 18),
                      label: Text('Desde ${_label(_from)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('payments-report-to'),
                      onPressed: busy ? null : () => _chooseDate(isFrom: false),
                      icon: const Icon(Icons.event_rounded, size: 18),
                      label: Text('Hasta ${_label(_to)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Para un solo día, deja la misma fecha en las dos.',
                style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _label(_from),
                  key: const Key('payments-report-day'),
                  style: AppTypography.bodyMd.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Text('Método de pago', style: labelStyle),
            const SizedBox(height: 6),
            DropdownButtonFormField<PaymentMethod?>(
              key: const Key('payments-report-method'),
              initialValue: _method,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos')),
                for (final method in PaymentMethod.selectable)
                  DropdownMenuItem(value: method, child: Text(method.label)),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => _method = value),
            ),
            const SizedBox(height: 14),
            Text('Cliente (opcional)', style: labelStyle),
            const SizedBox(height: 6),
            TextField(
              key: const Key('payments-report-customer'),
              controller: _customer,
              enabled: !busy,
              maxLength: 100,
              decoration: const InputDecoration(
                isDense: true,
                counterText: '',
                hintText: 'Nombre del cliente',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Text('Formato', style: labelStyle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final format in PaymentsReportFormat.values)
                  ChoiceChip(
                    key: Key('payments-report-format-${format.apiCode}'),
                    label: Text(format.label),
                    selected: _format == format,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => _format = format),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Incluye los pagos aprobados de reservas y consumos, quién los '
              'registró y los totales por método, con el logo de Mi Cancha.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  error,
                  key: const Key('payments-report-error'),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.statusDue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          key: const Key('payments-report-download'),
          onPressed: busy ? null : _download,
          icon: busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(busy ? 'Generando…' : 'Descargar'),
        ),
      ],
    );
  }
}
