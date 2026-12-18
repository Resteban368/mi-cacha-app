import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/stock_count.dart';
import '../bloc/stock_counts_cubit.dart';
import '../widgets/inventory_flow_widgets.dart';

/// Conteos físicos del inventario: el que está en curso y el historial.
class StockCountsPage extends StatelessWidget {
  const StockCountsPage({super.key});

  Future<void> _start(BuildContext context) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<StockCountsCubit>();
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Iniciar conteo físico'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se toma una foto del stock de los productos con control de '
              'inventario. Mientras cuentas puedes seguir vendiendo.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('count-name'),
              controller: name,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre (opcional)',
                hintText: 'Cierre de diciembre, Nevera…',
              ),
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
          ),
          Builder(
            builder: (ctx) => FilledButton(
              key: const Key('count-start-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Iniciar'),
            ),
          ),
        ],
      ),
    );
    final text = name.text;
    name.dispose();
    if (confirmed != true) return;
    final result = await cubit.start(name: text);
    if (result.count case final count?) {
      router.go(AppRoutes.businessStockCount.replaceFirst(':id', count.id));
    } else if (result.error case final error?) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return InventorySubPage(
      title: 'Conteo físico',
      subtitle: 'Cuenta lo que hay y ajusta el stock en bloque',
      icon: Icons.fact_check_rounded,
      backTo: AppRoutes.businessInventory,
      child: BlocBuilder<StockCountsCubit, StockCountsState>(
        builder: (context, state) {
          if (state.load == StockCountsLoad.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.load == StockCountsLoad.failure && state.items.isEmpty) {
            return LoadFailure(
              onRetry: () => context.read<StockCountsCubit>().load(),
            );
          }
          final open = state.open;
          final closed = [
            for (final c in state.items)
              if (!c.isOpen) c,
          ];
          return RefreshIndicator(
            onRefresh: () => context.read<StockCountsCubit>().load(),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 32),
              children: [
                if (open != null)
                  _OpenCountCard(count: open)
                else if (WriteAccessScope.canWrite(context))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      key: const Key('count-start'),
                      onPressed: () => _start(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Iniciar conteo'),
                    ),
                  ),
                const SizedBox(height: 20),
                Text('Historial', style: AppTypography.labelLg),
                const SizedBox(height: 8),
                if (closed.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Todavía no hay conteos terminados.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  )
                else
                  for (final count in closed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CountTile(count: count),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String _title(StockCount count) =>
    count.name ?? 'Conteo del ${AppFormatters.mediumDate(count.createdAt)}';

class _OpenCountCard extends StatelessWidget {
  const _OpenCountCard({required this.count});

  final StockCount count;

  @override
  Widget build(BuildContext context) {
    final s = count.summary;
    return FlowCard(
      key: const Key('count-open-card'),
      color: AppColors.warningTint,
      onTap: () => context.go(
        AppRoutes.businessStockCount.replaceFirst(':id', count.id),
      ),
      child: Row(
        children: [
          Icon(
            Icons.pending_actions_rounded,
            color: AppColors.warningInk,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Conteo en curso · ${_title(count)}',
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${s.counted} de ${s.products} productos contados',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.count});

  final StockCount count;

  @override
  Widget build(BuildContext context) {
    final s = count.summary;
    final approved = count.status == StockCountStatus.aprobado;
    return FlowCard(
      key: Key('count-${count.id}'),
      onTap: () => context.go(
        AppRoutes.businessStockCount.replaceFirst(':id', count.id),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _title(count),
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLg.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: count.status.label,
                      color: approved
                          ? AppColors.emerald600
                          : AppColors.slate500,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    AppFormatters.shortDate(count.closedAt ?? count.createdAt),
                    '${s.counted}/${s.products} contados',
                    if (approved) '${s.withDifference} con diferencia',
                    ?count.createdByName,
                  ].join(' · '),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          if (approved && (s.shortageValue > 0 || s.surplusValue > 0))
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (s.shortageValue > 0)
                  Text(
                    '−${AppFormatters.cop(s.shortageValue)}',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.statusDue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (s.surplusValue > 0)
                  Text(
                    '+${AppFormatters.cop(s.surplusValue)}',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.emerald600,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
