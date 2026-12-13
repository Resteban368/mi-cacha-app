import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/business_modules.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/entities/inventory.dart';
import '../bloc/inventory_reports_cubit.dart';
import '../widgets/sales_module_locked.dart';

/// Cómo cambiaron las existencias en un rango de fechas: inicial, entradas,
/// ventas, ajustes, anulaciones y final por producto.
class InventoryVariationPage extends StatelessWidget {
  const InventoryVariationPage({super.key});

  Future<void> _pickRange(BuildContext context) async {
    final cubit = context.read<InventoryVariationCubit>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: cubit.state.from,
        end: cubit.state.to,
      ),
      firstDate: DateTime(now.year - 2),
      lastDate: today,
      locale: const Locale('es', 'CO'),
      helpText: 'Rango de la variación',
      saveText: 'Aplicar',
      builder: (context, child) => MediaQuery.sizeOf(context).width < 600
          ? child!
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                  maxHeight: 640,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: child,
                ),
              ),
            ),
    );
    if (picked != null) await cubit.setRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    final topBar = AppTopBar(
      title: 'Variación del inventario',
      subtitle: 'Qué entró y qué salió en un rango de fechas',
      icon: Icons.stacked_line_chart_rounded,
      onBack: () => context.canPop()
          ? context.pop()
          : context.go(AppRoutes.businessInventory),
    );
    if (!BusinessModulesScope.salesOf(context)) {
      return Column(
        children: [
          topBar,
          const Expanded(child: SalesModuleLocked()),
        ],
      );
    }
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        topBar,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: BlocBuilder<InventoryVariationCubit, InventoryVariationState>(
              builder: (context, state) {
                final cubit = context.read<InventoryVariationCubit>();
                final rows = state.visible;
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  key: const Key('variation-range'),
                                  onPressed: () => _pickRange(context),
                                  icon: const Icon(
                                    Icons.date_range_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    '${AppFormatters.mediumDate(state.from)} – '
                                    '${AppFormatters.mediumDate(state.to)}',
                                  ),
                                ),
                                if (state.products.isNotEmpty ||
                                    state.productId != null)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 280,
                                    ),
                                    child: DropdownButtonFormField<String?>(
                                      key: const Key('variation-product'),
                                      initialValue: state.productId,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Producto',
                                        isDense: true,
                                      ),
                                      items: [
                                        const DropdownMenuItem(
                                          child: Text('Todos los productos'),
                                        ),
                                        for (final p in state.products)
                                          DropdownMenuItem(
                                            value: p.id,
                                            child: Text(
                                              p.name,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: cubit.setProduct,
                                    ),
                                  ),
                                FilterChip(
                                  key: const Key('variation-only-moved'),
                                  label: const Text('Solo con movimientos'),
                                  selected: state.onlyMoved,
                                  onSelected: (_) => cubit.toggleOnlyMoved(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ...switch (state.load) {
                              ReportLoad.loading => const [
                                Padding(
                                  padding: EdgeInsets.all(48),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                              ],
                              ReportLoad.failure => [
                                Center(
                                  child: Column(
                                    children: [
                                      Text(
                                        state.error ??
                                            'No pudimos cargar la variación.',
                                        textAlign: TextAlign.center,
                                        style: AppTypography.bodyMd.copyWith(
                                          color: AppColors.slate600,
                                        ),
                                      ),
                                      TextButton.icon(
                                        onPressed: cubit.load,
                                        icon: const Icon(Icons.refresh_rounded),
                                        label: const Text('Reintentar'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              ReportLoad.ready when rows.isEmpty => [
                                Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Text(
                                    state.items.isEmpty
                                        ? 'No hay productos con control de '
                                              'stock.'
                                        : 'Ningún producto tuvo movimientos '
                                              'en estas fechas.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodyMd.copyWith(
                                      color: AppColors.slate600,
                                    ),
                                  ),
                                ),
                              ],
                              ReportLoad.ready => [_VariationTable(rows: rows)],
                            },
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _VariationTable extends StatelessWidget {
  const _VariationTable({required this.rows});

  final List<InventoryVariationItem> rows;

  static String _signed(double value) =>
      value > 0 ? '+${AppFormatters.qty(value)}' : AppFormatters.qty(value);

  @override
  Widget build(BuildContext context) {
    final head = AppTypography.labelSm.copyWith(
      color: AppColors.slate500,
      fontWeight: FontWeight.w700,
    );
    final cell = AppTypography.bodySm.copyWith(color: AppColors.onSurface);
    DataColumn col(String label, {bool numeric = true}) => DataColumn(
      numeric: numeric,
      label: Text(label.toUpperCase(), style: head),
    );
    DataCell number(double value, {Color? color, bool strong = false}) =>
        DataCell(
          Text(
            AppFormatters.qty(value),
            style: cell.copyWith(
              color: color,
              fontWeight: strong ? FontWeight.w800 : null,
            ),
          ),
        );
    return Container(
      key: const Key('variation-table'),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 24,
          headingRowHeight: 40,
          columns: [
            col('Producto', numeric: false),
            col('Inicial'),
            col('Entradas'),
            col('Ventas'),
            col('Ajustes'),
            col('Anulaciones'),
            col('Final'),
          ],
          rows: [
            for (final r in rows)
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      r.productName,
                      style: cell.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  number(r.initialStock),
                  number(r.entries, color: AppColors.emerald600),
                  DataCell(
                    Text(
                      r.sales == 0 ? '0' : '−${AppFormatters.qty(r.sales)}',
                      style: cell.copyWith(color: AppColors.statusDue),
                    ),
                  ),
                  DataCell(
                    Text(
                      _signed(r.adjustments),
                      style: cell.copyWith(color: AppColors.amber500),
                    ),
                  ),
                  number(r.cancellations, color: AppColors.statusDeposit),
                  number(r.finalStock, strong: true),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
