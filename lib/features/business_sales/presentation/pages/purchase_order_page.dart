import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/cop_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/quantity_input_formatter.dart';
import '../../domain/entities/purchase_order.dart';
import '../bloc/purchase_orders_cubit.dart';
import '../widgets/inventory_flow_widgets.dart';
import 'purchase_orders_page.dart';

/// Una orden de compra: sus líneas, lo recibido y las acciones.
class PurchaseOrderPage extends StatelessWidget {
  const PurchaseOrderPage({super.key});

  @override
  Widget build(BuildContext context) => InventorySubPage(
    title: 'Orden de compra',
    subtitle: 'Detalle y recepción de mercancía',
    icon: Icons.local_shipping_rounded,
    backTo: AppRoutes.businessPurchaseOrders,
    child: BlocBuilder<PurchaseOrderCubit, PurchaseOrderState>(
      builder: (context, state) {
        final order = state.order;
        if (state.load == PurchaseLoad.loading && order == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (order == null) {
          return LoadFailure(
            onRetry: () {
              final id = GoRouterState.of(context).pathParameters['id'];
              if (id != null) context.read<PurchaseOrderCubit>().load(id);
            },
          );
        }
        final canAct = order.isOpen && WriteAccessScope.canWrite(context);
        final bottomInset = MediaQuery.paddingOf(context).bottom;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  canAct ? 16 : bottomInset + 32,
                ),
                children: [
                  _OrderHeader(order: order),
                  const SizedBox(height: 16),
                  Text('Productos', style: AppTypography.labelLg),
                  const SizedBox(height: 8),
                  for (final item in order.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ItemTile(item: item),
                    ),
                ],
              ),
            ),
            if (canAct) _ActionBar(order: order, busy: state.busy),
          ],
        );
      },
    ),
  );
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.order});

  final PurchaseOrder order;

  @override
  Widget build(BuildContext context) {
    final s = order.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Orden #${order.number}',
                style: AppTypography.headlineSm.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            StatusPill(
              label: order.status.label,
              color: purchaseStatusColor(order.status),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          [
            order.supplierName ?? 'Sin proveedor',
            'Creada ${AppFormatters.shortDate(order.createdAt)}',
            ?order.createdByName,
          ].join(' · '),
          style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
        ),
        if (order.expectedAt case final at?)
          Text(
            'Se espera el ${AppFormatters.mediumDate(at)}',
            style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
          ),
        if (order.note case final note?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(note, style: AppTypography.bodyMd),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MetricTile(
              label: 'Total pedido',
              value: AppFormatters.cop(s.total),
            ),
            MetricTile(
              label: 'Recibido',
              value: AppFormatters.cop(s.receivedValue),
              color: s.receivedValue > 0 ? AppColors.emerald600 : null,
            ),
            MetricTile(
              label: 'Unidades',
              value:
                  '${AppFormatters.qty(s.receivedUnits)} de '
                  '${AppFormatters.qty(s.orderedUnits)}',
            ),
          ],
        ),
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item});

  final PurchaseOrderItem item;

  @override
  Widget build(BuildContext context) {
    final unit = item.unit.abbreviation;
    final done = item.pendingQuantity == 0;
    return FlowCard(
      key: Key('po-item-${item.productId}'),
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
                  '${AppFormatters.qty(item.quantity)} $unit × '
                  '${AppFormatters.cop(item.unitCost)}',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
                Text(
                  done
                      ? 'Recibido completo'
                      : 'Recibido ${AppFormatters.qty(item.receivedQuantity)} · '
                            'faltan ${AppFormatters.qty(item.pendingQuantity)} $unit',
                  style: AppTypography.labelMd.copyWith(
                    color: done ? AppColors.emerald600 : AppColors.warningInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Text(
            AppFormatters.cop(item.lineTotal),
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.order, required this.busy});

  final PurchaseOrder order;
  final bool busy;

  Future<void> _receive(BuildContext context) async {
    final cubit = context.read<PurchaseOrderCubit>();
    final result = await showDialog<({List<ReceiveLine> lines, String? note})>(
      context: context,
      builder: (_) => _ReceiveDialog(order: order),
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await cubit.receive(result.lines, note: result.note);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error ?? 'Recepción registrada: el stock subió.'),
        ),
      );
  }

  Future<void> _cancel(BuildContext context) async {
    final cubit = context.read<PurchaseOrderCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Cancelar la orden #${order.number}'),
        content: Text(
          order.status == PurchaseOrderStatus.parcial
              ? 'Lo que ya llegó se queda en el stock; se cancela lo que falta.'
              : 'La orden se cancela y no entra nada al stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            key: const Key('po-cancel-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancelar orden'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final error = await cubit.cancel();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? 'Orden cancelada.')));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottomInset + 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        border: Border(top: BorderSide(color: AppColors.slate200)),
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('po-cancel'),
            tooltip: 'Cancelar orden',
            onPressed: busy ? null : () => _cancel(context),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const Spacer(),
          if (order.isEditable) ...[
            OutlinedButton(
              key: const Key('po-edit'),
              onPressed: busy
                  ? null
                  : () => context.go(
                      AppRoutes.businessPurchaseOrderEdit.replaceFirst(
                        ':id',
                        order.id,
                      ),
                    ),
              child: const Text('Editar'),
            ),
            const SizedBox(width: 8),
          ],
          FilledButton.icon(
            key: const Key('po-receive'),
            onPressed: busy ? null : () => _receive(context),
            icon: const Icon(Icons.move_to_inbox_rounded),
            label: Text(busy ? 'Guardando…' : 'Recibir mercancía'),
          ),
        ],
      ),
    );
  }
}

/// Qué llegó de cada producto: cantidad y, si cambió, el costo real.
class _ReceiveDialog extends StatefulWidget {
  const _ReceiveDialog({required this.order});

  final PurchaseOrder order;

  @override
  State<_ReceiveDialog> createState() => _ReceiveDialogState();
}

class _ReceiveDialogState extends State<_ReceiveDialog> {
  late final Map<String, TextEditingController> _qty;
  late final Map<String, TextEditingController> _cost;
  final _note = TextEditingController();
  String? _error;

  List<PurchaseOrderItem> get _pending => [
    for (final i in widget.order.items)
      if (i.pendingQuantity > 0) i,
  ];

  @override
  void initState() {
    super.initState();
    _qty = {
      for (final i in _pending)
        i.productId: TextEditingController(
          text: AppFormatters.qty(i.pendingQuantity),
        ),
    };
    _cost = {
      for (final i in _pending)
        i.productId: TextEditingController(
          text: CopInputFormatter.format(i.unitCost),
        ),
    };
  }

  @override
  void dispose() {
    for (final c in [..._qty.values, ..._cost.values, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final lines = <ReceiveLine>[];
    for (final item in _pending) {
      final text = _qty[item.productId]!.text;
      final quantity = text.trim().isEmpty ? 0.0 : AppFormatters.parseQty(text);
      if (quantity == null) {
        setState(() => _error = 'Revisa la cantidad de ${item.productName}.');
        return;
      }
      if (quantity == 0) continue;
      if (quantity > item.pendingQuantity) {
        setState(
          () => _error =
              'De ${item.productName} solo faltan '
              '${AppFormatters.qty(item.pendingQuantity)}.',
        );
        return;
      }
      final cost = CopInputFormatter.parse(_cost[item.productId]!.text);
      lines.add((
        productId: item.productId,
        quantity: quantity,
        unitCost: cost == item.unitCost ? null : cost,
      ));
    }
    if (lines.isEmpty) {
      setState(() => _error = 'Escribe qué cantidad llegó.');
      return;
    }
    Navigator.of(context).pop((
      lines: lines,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    scrollable: true,
    title: Text('Recibir orden #${widget.order.number}'),
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Escribe lo que llegó. Déjalo en 0 si de un producto no llegó nada.',
            style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
          ),
          const SizedBox(height: 10),
          for (final item in _pending)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    style: AppTypography.labelLg.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: Key('receive-qty-${item.productId}'),
                          controller: _qty[item.productId],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [quantityInputFormatter],
                          decoration: InputDecoration(
                            labelText:
                                'Llegó (faltan ${AppFormatters.qty(item.pendingQuantity)})',
                            suffixText: item.unit.abbreviation,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: Key('receive-cost-${item.productId}'),
                          controller: _cost[item.productId],
                          keyboardType: TextInputType.number,
                          inputFormatters: const [CopInputFormatter()],
                          decoration: const InputDecoration(
                            labelText: 'Costo c/u',
                            prefixText: r'$ ',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          TextField(
            key: const Key('receive-note'),
            controller: _note,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Nota (ej. número de factura)',
            ),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                error,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.statusDue,
                ),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('receive-confirm'),
        onPressed: _submit,
        child: const Text('Registrar recepción'),
      ),
    ],
  );
}
