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
          width: preview == null && !done
              ? 460
              : (MediaQuery.sizeOf(context).width - 96).clamp(300.0, 920.0),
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
          _ItemsTable(items: preview.items),
        ] else ...[
          if (preview.errors.isNotEmpty) _ErrorsTable(errors: preview.errors),
          if (preview.errorCount > preview.errors.length)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'y ${preview.errorCount - preview.errors.length} errores más…',
                style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
              ),
            ),
        ],
      ],
    );
  }
}

/// Filas por página en la vista previa.
const importPageSize = 10;

/// Tabla paginada de los productos que se crearían.
class _ItemsTable extends StatefulWidget {
  const _ItemsTable({required this.items});

  final List<ImportItem> items;

  @override
  State<_ItemsTable> createState() => _ItemsTableState();
}

class _ItemsTableState extends State<_ItemsTable> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final pages = (items.length / importPageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final start = page * importPageSize;
    final shown = items.skip(start).take(importPageSize).toList();
    final head = AppTypography.bodySm.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.slate500,
    );
    final cell = AppTypography.bodySm;
    String money(int? v) => v == null ? '—' : AppFormatters.cop(v);
    String qty(double? v) => v == null ? '—' : AppFormatters.qty(v);
    return _Paged(
      key: const Key('import-items'),
      from: start + 1,
      to: start + shown.length,
      total: items.length,
      page: page,
      pages: pages,
      onPage: (p) => setState(() => _page = p),
      table: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 38,
        dataRowMaxHeight: 38,
        columnSpacing: 20,
        horizontalMargin: 8,
        columns: [
          DataColumn(label: Text('Fila', style: head), numeric: true),
          DataColumn(label: Text('Código', style: head)),
          DataColumn(label: Text('Producto', style: head)),
          DataColumn(label: Text('Categoría', style: head)),
          DataColumn(label: Text('Unidad', style: head)),
          DataColumn(label: Text('Precio', style: head), numeric: true),
          DataColumn(label: Text('Costo', style: head), numeric: true),
          DataColumn(label: Text('Cantidad', style: head), numeric: true),
          DataColumn(label: Text('Mínimo', style: head), numeric: true),
        ],
        rows: [
          for (final item in shown)
            DataRow(
              cells: [
                DataCell(Text('${item.row}', style: cell)),
                DataCell(Text(item.code, style: cell)),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      item.name,
                      overflow: TextOverflow.ellipsis,
                      style: cell.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                DataCell(Text(item.category.label, style: cell)),
                DataCell(Text(item.unit, style: cell)),
                DataCell(Text(money(item.price), style: cell)),
                DataCell(Text(money(item.cost), style: cell)),
                DataCell(Text(qty(item.quantity), style: cell)),
                DataCell(Text(qty(item.minStock), style: cell)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Tabla paginada de los errores del archivo.
class _ErrorsTable extends StatefulWidget {
  const _ErrorsTable({required this.errors});

  final List<ImportIssue> errors;

  @override
  State<_ErrorsTable> createState() => _ErrorsTableState();
}

class _ErrorsTableState extends State<_ErrorsTable> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final errors = widget.errors;
    final pages = (errors.length / importPageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final start = page * importPageSize;
    final shown = errors.skip(start).take(importPageSize).toList();
    final head = AppTypography.bodySm.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.slate500,
    );
    return _Paged(
      key: const Key('import-errors-table'),
      from: start + 1,
      to: start + shown.length,
      total: errors.length,
      page: page,
      pages: pages,
      onPage: (p) => setState(() => _page = p),
      table: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 38,
        dataRowMaxHeight: 64,
        columnSpacing: 20,
        horizontalMargin: 8,
        columns: [
          DataColumn(label: Text('Fila', style: head), numeric: true),
          DataColumn(label: Text('Columna', style: head)),
          DataColumn(label: Text('Qué corregir', style: head)),
        ],
        rows: [
          for (final e in shown)
            DataRow(
              cells: [
                DataCell(
                  Text(
                    e.row == 0 ? '—' : '${e.row}',
                    style: AppTypography.bodySm,
                  ),
                ),
                DataCell(Text(e.column ?? '—', style: AppTypography.bodySm)),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Text(
                      e.message,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.statusDue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Tabla con desplazamiento horizontal y pie de paginación.
class _Paged extends StatelessWidget {
  const _Paged({
    super.key,
    required this.table,
    required this.from,
    required this.to,
    required this.total,
    required this.page,
    required this.pages,
    required this.onPage,
  });

  final Widget table;
  final int from;
  final int to;
  final int total;
  final int page;
  final int pages;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.slate200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: table,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Text(
            '$from–$to de $total',
            key: const Key('import-range'),
            style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
          ),
          const Spacer(),
          if (pages > 1) ...[
            IconButton(
              key: const Key('import-prev'),
              tooltip: 'Anterior',
              onPressed: page > 0 ? () => onPage(page - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              'Página ${page + 1} de $pages',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
            ),
            IconButton(
              key: const Key('import-next'),
              tooltip: 'Siguiente',
              onPressed: page < pages - 1 ? () => onPage(page + 1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ],
      ),
    ],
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
