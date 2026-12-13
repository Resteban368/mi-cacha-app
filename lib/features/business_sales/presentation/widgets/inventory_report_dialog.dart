import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/inventory_report.dart';
import '../bloc/inventory_reports_cubit.dart';

/// Elige el informe (saldo o valoración), su formato y, en la valoración, si
/// lleva el precio de venta; lo descarga y abre el menú de compartir del
/// teléfono para guardarlo o enviarlo.
Future<void> showInventoryReportDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) => sl<InventoryReportCubit>(),
        child: const InventoryReportDialog(),
      ),
    );

class InventoryReportDialog extends StatefulWidget {
  const InventoryReportDialog({super.key, this.share = _share});

  /// Entrega el archivo descargado al usuario (por defecto, el menú de
  /// compartir). Inyectable para probar sin plugins.
  final Future<void> Function(InventoryReportFile file) share;

  static Future<void> _share(InventoryReportFile file) async {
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
  State<InventoryReportDialog> createState() => _InventoryReportDialogState();
}

class _InventoryReportDialogState extends State<InventoryReportDialog> {
  var _type = InventoryReportType.balance;
  var _format = InventoryReportFormat.pdf;
  var _includeSalePrice = false;
  String? _shareError;

  Future<void> _download() async {
    setState(() => _shareError = null);
    final file = await context.read<InventoryReportCubit>().download((
      type: _type,
      format: _format,
      includeSalePrice: _includeSalePrice,
    ));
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InventoryReportCubit>().state;
    final busy = state.status == ReportDownload.downloading;
    final error = _shareError ?? state.message;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Descargar informe'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final type in InventoryReportType.values)
              _TypeOption(
                type: type,
                selected: _type == type,
                onTap: busy ? null : () => setState(() => _type = type),
              ),
            if (_type == InventoryReportType.valuation)
              SwitchListTile(
                key: const Key('report-sale-price'),
                contentPadding: EdgeInsets.zero,
                value: _includeSalePrice,
                onChanged: busy
                    ? null
                    : (value) => setState(() => _includeSalePrice = value),
                title: const Text('Incluir precio de venta'),
                subtitle: const Text(
                  'Suma el precio de venta y el valor total a ese precio.',
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Formato',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.slate500,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final format in InventoryReportFormat.values)
                  ChoiceChip(
                    key: Key('report-format-${format.apiCode}'),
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
              'Incluye los productos con control de stock. Lleva el logo de '
              'Mi Cancha, el nombre de tu negocio y la fecha de generación.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  error,
                  key: const Key('report-error'),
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
          key: const Key('report-download'),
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

class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final InventoryReportType type;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? AppColors.brandTeal.withValues(alpha: 0.08) : null,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('report-type-${type.apiCode}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.brandTeal : AppColors.slate200,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.brandTeal : AppColors.slate400,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: AppTypography.bodyMd.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      type.description,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
