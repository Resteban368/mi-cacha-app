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
import '../widgets/product_category_style.dart';
import '../widgets/sales_module_locked.dart';

/// Cuánto vale lo que hay en bodega: a costo promedio y a precio de venta,
/// por categoría y por producto.
class InventoryValuationPage extends StatelessWidget {
  const InventoryValuationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final topBar = AppTopBar(
      title: 'Valoración del inventario',
      subtitle: 'Lo que vale tu stock a costo y a precio de venta',
      icon: Icons.account_balance_wallet_rounded,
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
            child:
                BlocBuilder<InventoryValuationCubit, InventoryValuationState>(
                  builder: (context, state) {
                    final valuation = state.valuation;
                    return RefreshIndicator(
                      color: AppColors.brandTeal,
                      onRefresh: () =>
                          context.read<InventoryValuationCubit>().load(),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          bottomInset + 32,
                        ),
                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: switch (state.load) {
                                  ReportLoad.loading
                                      when valuation.categories.isEmpty =>
                                    const [
                                      Padding(
                                        padding: EdgeInsets.all(48),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      ),
                                    ],
                                  ReportLoad.failure
                                      when valuation.categories.isEmpty =>
                                    [
                                      Center(
                                        child: TextButton.icon(
                                          onPressed: () => context
                                              .read<InventoryValuationCubit>()
                                              .load(),
                                          icon: const Icon(
                                            Icons.refresh_rounded,
                                          ),
                                          label: const Text(
                                            'No pudimos cargar la valoración. '
                                            'Reintentar',
                                          ),
                                        ),
                                      ),
                                    ],
                                  _ => _content(valuation),
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          ),
        ),
      ],
    );
  }

  List<Widget> _content(InventoryValuation valuation) => [
    Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _Total(
          key: const Key('valuation-cost'),
          label: 'Valor a costo',
          value: valuation.totalCostValue,
          icon: Icons.shopping_bag_outlined,
          color: AppColors.slate700,
        ),
        _Total(
          key: const Key('valuation-sale'),
          label: 'Valor a precio de venta',
          value: valuation.totalSaleValue,
          icon: Icons.sell_outlined,
          color: AppColors.brandTeal,
        ),
        _Total(
          key: const Key('valuation-margin'),
          label: 'Ganancia esperada',
          value: valuation.expectedMargin,
          icon: Icons.trending_up_rounded,
          color: AppColors.emerald600,
        ),
      ],
    ),
    if (valuation.withoutCost > 0) ...[
      const SizedBox(height: 12),
      Container(
        key: const Key('valuation-no-cost'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.amber500.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: AppColors.amber500),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${valuation.withoutCost} '
                '${valuation.withoutCost == 1 ? 'producto no tiene' : 'productos no tienen'} '
                'costo registrado y cuentan como \$0 a costo. Registra una '
                'entrada de mercancía con su costo para incluirlos.',
                style: AppTypography.bodySm.copyWith(color: AppColors.slate700),
              ),
            ),
          ],
        ),
      ),
    ],
    const SizedBox(height: 20),
    if (valuation.categories.isEmpty)
      Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Aún no hay productos con control de stock. Actívalo en '
          'Inventario para ver cuánto vale lo que tienes.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMd.copyWith(color: AppColors.slate600),
        ),
      ),
    for (final category in valuation.categories) ...[
      _CategoryCard(category: category),
      const SizedBox(height: 10),
    ],
  ];
}

class _Total extends StatelessWidget {
  const _Total({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 220),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.slate500,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                AppFormatters.cop(value),
                style: AppTypography.headlineSm.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final InventoryValuationCategory category;

  @override
  Widget build(BuildContext context) {
    final c = category.category;
    final muted = AppTypography.bodySm.copyWith(color: AppColors.slate500);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: Key('valuation-category-${c.apiCode}'),
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.tint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(c.icon, color: c.color, size: 20),
        ),
        title: Text(
          c.label,
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          'Costo ${AppFormatters.cop(category.costValue)} · '
          'Venta ${AppFormatters.cop(category.saleValue)} · '
          '${category.items.length} '
          '${category.items.length == 1 ? 'producto' : 'productos'}',
          style: muted,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final item in category.items)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${AppFormatters.qty(item.stock)} · Costo prom. '
                          '${item.avgCost == null ? 'sin registrar' : AppFormatters.cop(item.avgCost!)}'
                          ' · Precio ${AppFormatters.cop(item.price)}',
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppFormatters.cop(item.costValue),
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'venta ${AppFormatters.cop(item.saleValue)}',
                        style: muted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
