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
import '../../domain/entities/product.dart';
import '../bloc/purchase_orders_cubit.dart';
import '../widgets/inventory_flow_widgets.dart';

/// Crea o edita una orden de compra (la nueva puede arrancar con lo que
/// falta según los mínimos).
class PurchaseOrderFormPage extends StatelessWidget {
  const PurchaseOrderFormPage({super.key, required this.backTo});

  /// A dónde vuelve "Volver" (el detalle si se edita, la lista si es nueva).
  final String backTo;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PurchaseOrderFormCubit, PurchaseOrderFormState>(
        buildWhen: (a, b) =>
            a.load != b.load || a.editingNumber != b.editingNumber,
        builder: (context, state) => InventorySubPage(
          title: state.editingNumber == null
              ? 'Nueva orden de compra'
              : 'Editar orden #${state.editingNumber}',
          subtitle: 'Qué pides, cuánto y a qué costo',
          icon: Icons.local_shipping_rounded,
          backTo: backTo,
          child: switch (state.load) {
            PurchaseLoad.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            PurchaseLoad.failure => LoadFailure(
              onRetry: () => context.read<PurchaseOrderFormCubit>().startNew(),
            ),
            PurchaseLoad.ready => const _FormBody(),
          },
        ),
      );
}

class _FormBody extends StatefulWidget {
  const _FormBody();

  @override
  State<_FormBody> createState() => _FormBodyState();
}

class _FormBodyState extends State<_FormBody> {
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(
      text: context.read<PurchaseOrderFormCubit>().state.note,
    );
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addProduct() async {
    final cubit = context.read<PurchaseOrderFormCubit>();
    final taken = {for (final l in cubit.state.lines) l.productId};
    final product = await showDialog<Product>(
      context: context,
      builder: (_) => _ProductPicker(
        products: [
          for (final p in cubit.state.products)
            if (!taken.contains(p.id)) p,
        ],
      ),
    );
    if (product != null) cubit.addProduct(product);
  }

  Future<void> _pickDate() async {
    final cubit = context.read<PurchaseOrderFormCubit>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: cubit.state.expectedAt ?? today,
      firstDate: today,
      lastDate: DateTime(now.year + 1, 12, 31),
      locale: const Locale('es', 'CO'),
      helpText: 'Fecha esperada de llegada',
    );
    if (picked != null) cubit.setExpectedAt(picked);
  }

  Future<void> _save() async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<PurchaseOrderFormCubit>();
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await cubit.save();
    if (result.order case final order?) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Orden #${order.number} guardada.')),
        );
      router.go(AppRoutes.businessPurchaseOrder.replaceFirst(':id', order.id));
    } else if (result.error case final error?) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PurchaseOrderFormCubit>();
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              BlocBuilder<PurchaseOrderFormCubit, PurchaseOrderFormState>(
                buildWhen: (a, b) =>
                    a.supplierId != b.supplierId ||
                    a.expectedAt != b.expectedAt ||
                    a.suppliers != b.suppliers,
                builder: (context, state) => Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 220,
                        maxWidth: 320,
                      ),
                      child: DropdownButtonFormField<String?>(
                        key: const Key('po-supplier'),
                        initialValue:
                            state.suppliers.any((s) => s.id == state.supplierId)
                            ? state.supplierId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Proveedor',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(child: Text('Sin proveedor')),
                          for (final s in state.suppliers)
                            DropdownMenuItem(
                              value: s.id,
                              child: Text(
                                s.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: cubit.setSupplier,
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('po-date'),
                      onPressed: _pickDate,
                      icon: const Icon(Icons.event_rounded, size: 18),
                      label: Text(
                        state.expectedAt == null
                            ? 'Fecha esperada'
                            : AppFormatters.mediumDate(state.expectedAt!),
                      ),
                    ),
                    if (state.expectedAt != null)
                      IconButton(
                        tooltip: 'Quitar fecha',
                        onPressed: () => cubit.setExpectedAt(null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('po-note'),
                controller: _note,
                maxLength: 300,
                onChanged: cubit.setNote,
                decoration: const InputDecoration(labelText: 'Nota (opcional)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text('Productos', style: AppTypography.labelLg),
                  ),
                  OutlinedButton.icon(
                    key: const Key('po-add-product'),
                    onPressed: _addProduct,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Agregar producto'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BlocBuilder<PurchaseOrderFormCubit, PurchaseOrderFormState>(
                buildWhen: (a, b) =>
                    a.lines.length != b.lines.length ||
                    a.lines.map((l) => l.productId).join() !=
                        b.lines.map((l) => l.productId).join(),
                builder: (context, state) => state.lines.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Agrega los productos que vas a pedir.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.slate500,
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (final line in state.lines)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _LineCard(
                                key: ValueKey(line.productId),
                                line: line,
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(16, 10, 16, bottomInset + 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            border: Border(top: BorderSide(color: AppColors.slate200)),
          ),
          child: BlocBuilder<PurchaseOrderFormCubit, PurchaseOrderFormState>(
            buildWhen: (a, b) => a.total != b.total || a.canSave != b.canSave,
            builder: (context, state) => Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.slate500,
                        ),
                      ),
                      Text(
                        AppFormatters.cop(state.total),
                        key: const Key('po-total'),
                        style: AppTypography.headlineSm.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  key: const Key('po-save'),
                  onPressed: state.canSave ? _save : null,
                  child: Text(state.saving ? 'Guardando…' : 'Guardar orden'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LineCard extends StatefulWidget {
  const _LineCard({super.key, required this.line});

  final PurchaseFormLine line;

  @override
  State<_LineCard> createState() => _LineCardState();
}

class _LineCardState extends State<_LineCard> {
  late final _quantity = TextEditingController(
    text: AppFormatters.qty(widget.line.quantity),
  );
  late final _cost = TextEditingController(
    text: CopInputFormatter.format(widget.line.unitCost),
  );

  @override
  void dispose() {
    _quantity.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PurchaseOrderFormCubit>();
    final id = widget.line.productId;
    return FlowCard(
      key: Key('po-line-$id'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.line.productName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                key: Key('po-remove-$id'),
                tooltip: 'Quitar',
                visualDensity: VisualDensity.compact,
                onPressed: () => cubit.removeLine(id),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Key('po-qty-$id'),
                  controller: _quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [quantityInputFormatter],
                  onChanged: (text) => cubit.setQuantity(
                    id,
                    AppFormatters.parseQty(
                          text.replaceFirst(RegExp(r'[.,]$'), ''),
                        ) ??
                        0,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Cantidad',
                    suffixText: widget.line.unit,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: Key('po-cost-$id'),
                  controller: _cost,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [CopInputFormatter()],
                  onChanged: (text) =>
                      cubit.setUnitCost(id, CopInputFormatter.parse(text)),
                  decoration: const InputDecoration(
                    labelText: 'Costo c/u',
                    prefixText: r'$ ',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              BlocSelector<PurchaseOrderFormCubit, PurchaseOrderFormState, int>(
                selector: (state) =>
                    state.lines
                        .where((l) => l.productId == id)
                        .firstOrNull
                        ?.total ??
                    0,
                builder: (context, total) => SizedBox(
                  width: 92,
                  child: Text(
                    AppFormatters.cop(total),
                    textAlign: TextAlign.end,
                    style: AppTypography.labelLg.copyWith(
                      fontWeight: FontWeight.w800,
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

/// Elige un producto de la lista (con búsqueda).
class _ProductPicker extends StatefulWidget {
  const _ProductPicker({required this.products});

  final List<Product> products;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final text = _query.trim().toLowerCase();
    final shown = [
      for (final p in widget.products)
        if (text.isEmpty ||
            p.name.toLowerCase().contains(text) ||
            (p.code?.toLowerCase().contains(text) ?? false))
          p,
    ];
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Agregar producto'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              key: const Key('po-picker-search'),
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Buscar producto o código',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        'No hay productos para agregar.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.slate500,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final p = shown[i];
                        return ListTile(
                          key: Key('po-pick-${p.id}'),
                          dense: true,
                          title: Text(p.name),
                          subtitle: Text([?p.code, p.unit.name].join(' · ')),
                          onTap: () => Navigator.of(context).pop(p),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
