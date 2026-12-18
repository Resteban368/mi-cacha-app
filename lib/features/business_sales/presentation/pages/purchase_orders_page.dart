import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/purchase_order.dart';
import '../bloc/purchase_orders_cubit.dart';
import '../widgets/inventory_flow_widgets.dart';

/// Color de la etiqueta de estado de una orden de compra.
Color purchaseStatusColor(PurchaseOrderStatus status) => switch (status) {
  PurchaseOrderStatus.pendiente => AppColors.warningInk,
  PurchaseOrderStatus.parcial => AppColors.brandTeal,
  PurchaseOrderStatus.recibida => AppColors.emerald600,
  PurchaseOrderStatus.cancelada => AppColors.slate500,
};

/// Órdenes de compra a proveedores.
class PurchaseOrdersPage extends StatelessWidget {
  const PurchaseOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return InventorySubPage(
      title: 'Órdenes de compra',
      subtitle: 'Pide a tus proveedores y recibe la mercancía',
      icon: Icons.local_shipping_rounded,
      backTo: AppRoutes.businessInventory,
      child: BlocBuilder<PurchaseOrdersCubit, PurchaseOrdersState>(
        builder: (context, state) {
          if (state.load == PurchaseLoad.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.load == PurchaseLoad.failure && state.items.isEmpty) {
            return LoadFailure(
              onRetry: () => context.read<PurchaseOrdersCubit>().load(),
            );
          }
          final canWrite = WriteAccessScope.canWrite(context);
          return RefreshIndicator(
            onRefresh: () => context.read<PurchaseOrdersCubit>().load(),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 32),
              children: [
                if (canWrite)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        key: const Key('po-new'),
                        onPressed: () =>
                            context.go(AppRoutes.businessPurchaseOrderNew),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Nueva orden'),
                      ),
                      if (state.suggestions > 0)
                        OutlinedButton.icon(
                          key: const Key('po-suggested'),
                          onPressed: () => context.go(
                            '${AppRoutes.businessPurchaseOrderNew}?sugeridas=1',
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: Text(
                            'Pedir lo que falta (${state.suggestions})',
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      key: const Key('po-filter-all'),
                      label: const Text('Todas'),
                      selected: state.status == null,
                      onSelected: (_) =>
                          context.read<PurchaseOrdersCubit>().setStatus(null),
                    ),
                    for (final status in PurchaseOrderStatus.values)
                      ChoiceChip(
                        key: Key('po-filter-${status.apiCode}'),
                        label: Text(status.label),
                        selected: state.status == status,
                        onSelected: (_) => context
                            .read<PurchaseOrdersCubit>()
                            .setStatus(status),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (state.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      state.status == null
                          ? 'Todavía no has creado órdenes de compra.'
                          : 'No hay órdenes con este estado.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  )
                else
                  for (final order in state.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _OrderTile(order: order),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final PurchaseOrder order;

  @override
  Widget build(BuildContext context) {
    final s = order.summary;
    return FlowCard(
      key: Key('po-${order.id}'),
      onTap: () => context.go(
        AppRoutes.businessPurchaseOrder.replaceFirst(':id', order.id),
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
                        'Orden #${order.number}'
                        '${order.supplierName == null ? '' : ' · ${order.supplierName}'}',
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLg.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: order.status.label,
                      color: purchaseStatusColor(order.status),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    AppFormatters.shortDate(order.createdAt),
                    '${AppFormatters.qty(s.receivedUnits)}/'
                        '${AppFormatters.qty(s.orderedUnits)} recibidas',
                    if (order.expectedAt case final at?)
                      'Llega ${AppFormatters.shortDate(at)}',
                  ].join(' · '),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          Text(
            AppFormatters.cop(s.total),
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w800),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
