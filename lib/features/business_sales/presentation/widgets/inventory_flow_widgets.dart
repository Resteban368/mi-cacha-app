import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/session/business_modules.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_top_bar.dart';
import 'sales_module_locked.dart';

/// Marco de las pantallas hijas del inventario (conteos, órdenes de compra):
/// barra superior con "Volver", aviso si el módulo de ventas no está activo y
/// contenido centrado.
class InventorySubPage extends StatelessWidget {
  const InventorySubPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.backTo,
    required this.child,
    this.maxWidth = 900,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  /// A dónde vuelve "Volver" si no hay pantalla anterior.
  final String backTo;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final topBar = AppTopBar(
      title: title,
      subtitle: subtitle,
      icon: icon,
      onBack: () => context.canPop() ? context.pop() : context.go(backTo),
    );
    if (!BusinessModulesScope.salesOf(context)) {
      return Column(
        children: [
          topBar,
          const Expanded(child: SalesModuleLocked()),
        ],
      );
    }
    return Column(
      children: [
        topBar,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Etiqueta de color para un estado.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: AppTypography.labelSm.copyWith(
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}

/// Dato corto con título arriba (totales, avance).
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.slate200),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: AppTypography.labelSm.copyWith(color: AppColors.slate500),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.labelLg.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color ?? AppColors.onSurface,
          ),
        ),
      ],
    ),
  );
}

/// Tarjeta blanca con borde, para las filas de las listas.
class FlowCard extends StatelessWidget {
  const FlowCard({super.key, required this.child, this.onTap, this.color});

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? AppColors.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.slate200),
        ),
        child: child,
      ),
    ),
  );
}

/// Tarea larga sin datos todavía o con error al cargar.
class LoadFailure extends StatelessWidget {
  const LoadFailure({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: onRetry,
      icon: const Icon(Icons.refresh_rounded),
      label: const Text('No se pudo cargar. Reintentar'),
    ),
  );
}

/// Muestra [text] en una barra inferior.
void showFlowSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
