import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/quantity_input_formatter.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/entities/stock_count.dart';
import '../bloc/stock_counts_cubit.dart';
import '../widgets/inventory_flow_widgets.dart';

/// Un conteo físico: se escribe lo que hay de cada producto, se guarda por
/// partes y al final se aprueba para ajustar el stock.
class StockCountPage extends StatelessWidget {
  const StockCountPage({super.key});

  @override
  Widget build(BuildContext context) => InventorySubPage(
    title: 'Conteo físico',
    subtitle: 'Cuenta producto por producto',
    icon: Icons.fact_check_rounded,
    backTo: AppRoutes.businessStockCounts,
    child: BlocBuilder<StockCountCubit, StockCountState>(
      buildWhen: (a, b) => a.load != b.load || a.count?.id != b.count?.id,
      builder: (context, state) {
        if (state.load == StockCountsLoad.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.count == null) {
          return LoadFailure(
            onRetry: () {
              final id = GoRouterState.of(context).pathParameters['id'];
              if (id != null) context.read<StockCountCubit>().load(id);
            },
          );
        }
        return const _CountBody();
      },
    ),
  );
}

class _CountBody extends StatelessWidget {
  const _CountBody();

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final cubit = context.read<StockCountCubit>();
    // Estado de la orden (abierto/cerrado) y lista: no se reconstruyen al teclear.
    return BlocBuilder<StockCountCubit, StockCountState>(
      buildWhen: (a, b) =>
          a.count?.status != b.count?.status ||
          !listEquals(a.visible, b.visible) ||
          a.filter != b.filter,
      builder: (context, state) {
        final count = state.count!;
        final editable = count.isOpen && WriteAccessScope.canWrite(context);
        final rows = state.visible;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: _Header(count: count),
            ),
            if (count.isOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _SearchAndFilters(cubit: cubit),
              ),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: Text(
                        'No hay productos con este filtro.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.slate500,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        editable ? 16 : bottomInset + 32,
                      ),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => editable
                          ? _CountRow(
                              key: ValueKey(rows[i].productId),
                              item: rows[i],
                            )
                          : _ReadOnlyRow(item: rows[i]),
                    ),
            ),
            if (editable) const _ActionBar(),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.count});

  final StockCount count;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      count.name ?? 'Iniciado el ${AppFormatters.mediumDate(count.createdAt)}',
      ?count.createdByName,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                subtitle,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLg.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            StatusPill(
              label: count.status.label,
              color: switch (count.status) {
                StockCountStatus.abierto => AppColors.warningInk,
                StockCountStatus.aprobado => AppColors.emerald600,
                StockCountStatus.cancelado => AppColors.slate500,
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        BlocSelector<StockCountCubit, StockCountState, StockCountSummary>(
          selector: (state) => state.summary,
          builder: (context, s) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MetricTile(
                label: 'Contados',
                value: '${s.counted} de ${s.products}',
              ),
              MetricTile(
                label: 'Con diferencia',
                value: '${s.withDifference}',
                color: s.withDifference > 0 ? AppColors.warningInk : null,
              ),
              MetricTile(
                label: 'Faltante',
                value: AppFormatters.cop(s.shortageValue),
                color: s.shortageValue > 0 ? AppColors.statusDue : null,
              ),
              MetricTile(
                label: 'Sobrante',
                value: AppFormatters.cop(s.surplusValue),
                color: s.surplusValue > 0 ? AppColors.emerald600 : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({required this.cubit});

  final StockCountCubit cubit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        key: const Key('count-search'),
        onChanged: cubit.search,
        decoration: const InputDecoration(
          hintText: 'Buscar producto o código',
          prefixIcon: Icon(Icons.search_rounded),
          isDense: true,
        ),
      ),
      const SizedBox(height: 8),
      BlocSelector<StockCountCubit, StockCountState, StockCountFilter>(
        selector: (state) => state.filter,
        builder: (context, filter) => Wrap(
          spacing: 6,
          children: [
            for (final (value, label) in const [
              (StockCountFilter.all, 'Todos'),
              (StockCountFilter.pending, 'Sin contar'),
              (StockCountFilter.differences, 'Con diferencia'),
            ])
              ChoiceChip(
                key: Key('count-filter-${value.name}'),
                label: Text(label),
                selected: filter == value,
                onSelected: (_) => cubit.filter(value),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Texto con la diferencia: "Faltan 2", "Sobran 1,5" o "Cuadra".
({String text, Color color}) _differenceLabel(
  double? difference,
  String unit,
) => switch (difference) {
  null => (text: 'Sin contar', color: AppColors.slate500),
  0 => (text: 'Cuadra', color: AppColors.emerald600),
  < 0 => (
    text: 'Faltan ${AppFormatters.qty(-difference)} $unit',
    color: AppColors.statusDue,
  ),
  _ => (
    text: 'Sobran ${AppFormatters.qty(difference)} $unit',
    color: AppColors.warningInk,
  ),
};

class _CountRow extends StatefulWidget {
  const _CountRow({super.key, required this.item});

  final StockCountItem item;

  @override
  State<_CountRow> createState() => _CountRowState();
}

class _CountRowState extends State<_CountRow> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final counted = context.read<StockCountCubit>().state.countedOf(
      widget.item,
    );
    _controller = TextEditingController(
      text: counted == null ? '' : AppFormatters.qty(counted),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    // "2," a medias cuenta como 2; vacío deja el producto sin contar.
    final clean = text.trim().replaceFirst(RegExp(r'[.,]$'), '');
    context.read<StockCountCubit>().setCounted(
      widget.item.productId,
      clean.isEmpty ? null : AppFormatters.parseQty(clean),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final unit = item.unit.abbreviation;
    return FlowCard(
      key: Key('count-row-${item.productId}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  [
                    ?item.code,
                    'Sistema: ${AppFormatters.qty(item.expectedStock)} $unit',
                  ].join(' · '),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
                BlocSelector<StockCountCubit, StockCountState, double?>(
                  selector: (state) => state.differenceOf(item),
                  builder: (context, difference) {
                    final label = _differenceLabel(difference, unit);
                    return Text(
                      label.text,
                      key: Key('count-diff-${item.productId}'),
                      style: AppTypography.labelMd.copyWith(
                        color: label.color,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: TextField(
              key: Key('count-input-${item.productId}'),
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [quantityInputFormatter],
              textAlign: TextAlign.end,
              onChanged: _changed,
              textInputAction: TextInputAction.next,
              style: AppTypography.headlineSm.copyWith(
                fontWeight: FontWeight.w800,
              ),
              decoration: InputDecoration(
                labelText: 'Contado',
                suffixText: unit,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({required this.item});

  final StockCountItem item;

  @override
  Widget build(BuildContext context) {
    final unit = item.unit.abbreviation;
    final counted = item.countedStock;
    final difference = counted == null
        ? null
        : ((counted - item.expectedStock) * 1000).round() / 1000;
    final label = _differenceLabel(difference, unit);
    return FlowCard(
      key: Key('count-row-${item.productId}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Sistema ${AppFormatters.qty(item.expectedStock)} · '
                  'Contado ${counted == null ? '—' : AppFormatters.qty(counted)} $unit',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          Text(
            label.text,
            style: AppTypography.labelMd.copyWith(
              color: label.color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Guardar, aprobar y cancelar el conteo.
class _ActionBar extends StatelessWidget {
  const _ActionBar();

  Future<void> _save(BuildContext context) async {
    final error = await context.read<StockCountCubit>().save();
    if (!context.mounted) return;
    showFlowSnack(context, error ?? 'Conteo guardado.');
  }

  Future<void> _approve(BuildContext context) async {
    final cubit = context.read<StockCountCubit>();
    final summary = cubit.state.summary;
    final reason = await showDialog<StockAdjustmentReason>(
      context: context,
      builder: (_) => _ApproveDialog(summary: summary),
    );
    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await cubit.approve(reason);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error ?? 'Conteo aprobado: el stock se ajustó.'),
        ),
      );
  }

  Future<void> _cancel(BuildContext context) async {
    final cubit = context.read<StockCountCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancelar el conteo'),
        content: const Text(
          'Se descarta lo contado y el stock no cambia. ¿Cancelar el conteo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Seguir contando'),
          ),
          FilledButton(
            key: const Key('count-cancel-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancelar conteo'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final error = await cubit.cancel();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? 'Conteo cancelado.')));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return BlocBuilder<StockCountCubit, StockCountState>(
      buildWhen: (a, b) =>
          a.isDirty != b.isDirty ||
          a.busy != b.busy ||
          a.summary.counted != b.summary.counted,
      builder: (context, state) => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, bottomInset + 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          border: Border(top: BorderSide(color: AppColors.slate200)),
        ),
        child: Row(
          children: [
            IconButton(
              key: const Key('count-cancel'),
              tooltip: 'Cancelar conteo',
              onPressed: state.busy ? null : () => _cancel(context),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
            const Spacer(),
            OutlinedButton(
              key: const Key('count-save'),
              onPressed: state.busy || !state.isDirty
                  ? null
                  : () => _save(context),
              child: Text(state.busy ? 'Guardando…' : 'Guardar'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('count-approve'),
              onPressed: state.busy || state.summary.counted == 0
                  ? null
                  : () => _approve(context),
              child: const Text('Aprobar conteo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.summary});

  final StockCountSummary summary;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> {
  StockAdjustmentReason _reason = StockAdjustmentReason.conteo;

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      title: const Text('Aprobar conteo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.withDifference == 0
                ? 'Todo lo contado coincide con el sistema: no habrá ajustes.'
                : 'Se ajustarán ${s.withDifference} productos. '
                      'Faltante ${AppFormatters.cop(s.shortageValue)} · '
                      'Sobrante ${AppFormatters.cop(s.surplusValue)}.',
          ),
          if (s.pending > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${s.pending} productos sin contar no se tocan.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
            ),
          ],
          const SizedBox(height: 12),
          Text('Motivo de los ajustes', style: AppTypography.labelLg),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final reason in StockAdjustmentReason.values)
                ChoiceChip(
                  key: Key('approve-reason-${reason.apiCode}'),
                  label: Text(reason.label),
                  selected: _reason == reason,
                  onSelected: (_) => setState(() => _reason = reason),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Volver'),
        ),
        FilledButton(
          key: const Key('count-approve-confirm'),
          onPressed: () => Navigator.of(context).pop(_reason),
          child: const Text('Aprobar'),
        ),
      ],
    );
  }
}
