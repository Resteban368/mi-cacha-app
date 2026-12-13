import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/inventory_import.dart';
import '../../domain/entities/inventory_report.dart';
import '../bloc/inventory_reports_cubit.dart';

/// Carga de productos nuevos desde un Excel: baja la plantilla, elige el
/// archivo, muestra qué se crearía (o qué corregir) y confirma.
///
/// Devuelve `true` si se crearon productos, para que la pantalla recargue.
Future<bool> showInventoryImportDialog(BuildContext context) async {
  final created = await showDialog<bool>(
    context: context,
    builder: (_) => BlocProvider(
      create: (_) => sl<InventoryImportCubit>(),
      child: const InventoryImportDialog(),
    ),
  );
  return created ?? false;
}

class InventoryImportDialog extends StatefulWidget {
  const InventoryImportDialog({
    super.key,
    this.pick = _pick,
    this.share = _share,
  });

  /// Abre el selector de archivos; `null` si se cancela. Inyectable para
  /// probar sin plugins.
  final Future<InventoryImportFile?> Function() pick;

  /// Entrega la plantilla al usuario (menú de compartir).
  final Future<void> Function(InventoryReportFile file) share;

  static Future<InventoryImportFile?> _pick() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (picked.isEmpty) return null;
    final file = picked.first;
    return InventoryImportFile(
      name: file.name,
      bytes: await file.readAsBytes(),
    );
  }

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
  State<InventoryImportDialog> createState() => _InventoryImportDialogState();
}

class _InventoryImportDialogState extends State<InventoryImportDialog> {
  String? _localError;

  Future<void> _template() async {
    setState(() => _localError = null);
    final file = await context.read<InventoryImportCubit>().downloadTemplate();
    if (file == null || !mounted) return;
    try {
      await widget.share(file);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _localError = 'No se pudo abrir la plantilla. Intenta de nuevo.',
        );
      }
    }
  }

  Future<void> _choose() async {
    setState(() => _localError = null);
    final cubit = context.read<InventoryImportCubit>();
    final InventoryImportFile? file;
    try {
      file = await widget.pick();
    } catch (_) {
      if (mounted) {
        setState(
          () => _localError = 'No se pudo abrir el archivo. Intenta de nuevo.',
        );
      }
      return;
    }
    if (file == null || !mounted) return;
    await cubit.review(file);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InventoryImportCubit>().state;
    final cubit = context.read<InventoryImportCubit>();
    final preview = state.preview;
    final done = state.step == ImportStep.done;
    final canConfirm = state.step == ImportStep.reviewed && preview!.valid;
    return PopScope(
      canPop: !state.busy,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cargar productos desde Excel'),
        scrollable: true,
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (done)
                _Done(result: state.result!)
              else if (preview != null)
                _Review(preview: preview, file: state.file!)
              else
                _Intro(busy: state.busy, onTemplate: _template),
              if (state.step == ImportStep.reviewing ||
                  state.step == ImportStep.importing)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if ((_localError ?? state.message) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _localError ?? state.message!,
                    key: const Key('import-error'),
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
          if (done)
            FilledButton(
              key: const Key('import-close'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Listo'),
            )
          else ...[
            TextButton(
              onPressed: state.busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            if (preview != null)
              OutlinedButton(
                key: const Key('import-other-file'),
                onPressed: state.busy
                    ? null
                    : () {
                        cubit.reset();
                        _choose();
                      },
                child: const Text('Elegir otro'),
              ),
            if (canConfirm)
              FilledButton.icon(
                key: const Key('import-confirm'),
                onPressed: state.busy ? null : cubit.confirm,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  preview.items.length == 1
                      ? 'Cargar 1 producto'
                      : 'Cargar ${preview.items.length} productos',
                ),
              )
            else if (preview == null)
              FilledButton.icon(
                key: const Key('import-choose'),
                onPressed: state.busy ? null : _choose,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Elegir archivo'),
              ),
          ],
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.busy, required this.onTemplate});

  final bool busy;
  final VoidCallback onTemplate;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Crea varios productos nuevos de una vez.',
        style: AppTypography.bodyMd.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      for (final line in const [
        '1. Descarga la plantilla y llénala en Excel.',
        '2. Elige el archivo: te mostramos qué se va a crear.',
        '3. Si todo está bien, confirma la carga.',
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            line,
            style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        'Solo crea productos nuevos: si un nombre o código ya existe, el '
        'archivo se rechaza. Lo que traiga cantidad entra como entrada de '
        'mercancía, con su costo. Máximo 500 productos.',
        style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('import-template'),
        onPressed: busy ? null : onTemplate,
        icon: const Icon(Icons.download_rounded, size: 18),
        label: const Text('Descargar plantilla'),
      ),
    ],
  );
}

class _Review extends StatelessWidget {
  const _Review({required this.preview, required this.file});

  final InventoryImportPreview preview;
  final InventoryImportFile file;

  static const _shown = 8;

  @override
  Widget build(BuildContext context) {
    final ok = preview.valid;
    final color = ok ? AppColors.brandTeal : AppColors.statusDue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          file.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
        ),
        const SizedBox(height: 8),
        Container(
          key: Key(ok ? 'import-ok' : 'import-errors'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color),
          ),
          child: Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.error_rounded,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ok
                      ? '${preview.items.length} '
                            '${preview.items.length == 1 ? 'producto listo' : 'productos listos'} '
                            'para cargar.'
                      : preview.errorCount == 0
                      ? 'El archivo no tiene productos.'
                      : '${preview.errorCount} '
                            '${preview.errorCount == 1 ? 'error' : 'errores'}: '
                            'no se cargó nada. Corrígelos en el Excel y '
                            'elige el archivo otra vez.',
                  style: AppTypography.bodyMd.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (ok) ...[
          Text(
            '${preview.withStock} con existencias · '
            'costo total ${AppFormatters.cop(preview.totalCost)}',
            style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
          ),
          const SizedBox(height: 8),
          for (final item in preview.items.take(_shown)) _ItemRow(item: item),
          if (preview.items.length > _shown)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'y ${preview.items.length - _shown} más…',
                style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
              ),
            ),
        ] else ...[
          for (final issue in preview.errors)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: issue.row == 0
                          ? 'Archivo: '
                          : 'Fila ${issue.row}'
                                '${issue.column == null ? '' : ' · ${issue.column}'}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: issue.message),
                  ],
                ),
                style: AppTypography.bodySm,
              ),
            ),
          if (preview.errorCount > preview.errors.length)
            Text(
              'y ${preview.errorCount - preview.errors.length} errores más…',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
            ),
        ],
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final ImportItem item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '${item.code} · ${item.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          item.quantity == null
              ? 'sin stock'
              : '${AppFormatters.qty(item.quantity!)} ${item.unit}',
          style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
        ),
      ],
    ),
  );
}

class _Done extends StatelessWidget {
  const _Done({required this.result});

  final InventoryImportResult result;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('import-done'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(Icons.check_circle_rounded, color: AppColors.brandTeal, size: 48),
      const SizedBox(height: 10),
      Text(
        result.created == 1
            ? 'Se creó 1 producto.'
            : 'Se crearon ${result.created} productos.',
        textAlign: TextAlign.center,
        style: AppTypography.bodyMd.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        result.entries == 0
            ? 'Ninguno traía cantidad.'
            : '${result.entries} '
                  '${result.entries == 1 ? 'entrada de mercancía' : 'entradas de mercancía'} '
                  'por ${AppFormatters.cop(result.totalCost)}.',
        textAlign: TextAlign.center,
        style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
      ),
    ],
  );
}
