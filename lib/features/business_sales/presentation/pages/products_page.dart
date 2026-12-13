import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/session/business_modules.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/cop_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_add_fab.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';
import '../../domain/entities/product.dart';
import '../../domain/usecases/sales_usecases.dart';
import '../bloc/products_cubit.dart';
import '../widgets/sales_module_locked.dart';
import '../widgets/product_category_style.dart';

/// Catálogo de lo que vende el negocio por unidad. Los productos no se
/// borran: se desactivan para dejar de ofrecerlos.
class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  Future<void> _edit(BuildContext context, [Product? product]) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<ProductsCubit>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ProductDialog(
        product: product,
        units: cubit.state.units,
        onSave: (draft) => cubit.save(draft),
      ),
    );
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            product == null ? 'Producto creado.' : 'Producto actualizado.',
          ),
        ),
      );
  }

  Future<void> _toggle(
    BuildContext context,
    Product product,
    bool active,
  ) async {
    if (!ensureCanWrite(context)) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<ProductsCubit>().setActive(
      product,
      active,
    );
    if (error == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.statusDue),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!BusinessModulesScope.salesOf(context)) {
      return Column(
        children: [
          AppTopBar(
            title: 'Productos',
            subtitle: 'Lo que vendes por unidad',
            icon: Icons.inventory_2_rounded,
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.businessInventory),
          ),
          const Expanded(child: SalesModuleLocked()),
        ],
      );
    }
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canWrite = WriteAccessScope.canWrite(context);

    return Stack(
      children: [
        Column(
          children: [
            AppTopBar(
              title: 'Productos',
              subtitle: 'Lo que vendes por unidad',
              icon: Icons.inventory_2_rounded,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.businessInventory),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: BlocBuilder<ProductsCubit, ProductsState>(
                  builder: (context, state) => switch (state.load) {
                    ProductsLoad.loading => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    ProductsLoad.failure => Center(
                      child: TextButton.icon(
                        onPressed: () => context.read<ProductsCubit>().load(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text(
                          'No pudimos cargar los productos. Reintentar',
                        ),
                      ),
                    ),
                    ProductsLoad.ready when state.products.isEmpty => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Agrega lo que vendes: agua, bebidas hidratantes, '
                          'snacks, alquiler de petos o balones…',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.slate600,
                          ),
                        ),
                      ),
                    ),
                    ProductsLoad.ready => _ProductsView(
                      products: state.products,
                      bottomInset: bottomInset,
                      onEdit: canWrite ? (p) => _edit(context, p) : null,
                      onToggle: canWrite
                          ? (p, active) => _toggle(context, p, active)
                          : null,
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
        if (canWrite)
          Positioned(
            right: 16,
            bottom: bottomInset + 16,
            child: AppAddFab(
              tooltip: 'Nuevo producto',
              onPressed: () => _edit(context),
            ),
          ),
      ],
    );
  }
}

/// Filas por página de la tabla de productos.
const productsPageSize = 15;

/// Buscador + lista de productos: tabla en pantallas anchas, tarjetas en
/// angostas. Pagina para no pintar cientos de filas de golpe.
class _ProductsView extends StatefulWidget {
  const _ProductsView({
    required this.products,
    required this.bottomInset,
    this.onEdit,
    this.onToggle,
  });

  final List<Product> products;
  final double bottomInset;
  final void Function(Product product)? onEdit;
  final void Function(Product product, bool active)? onToggle;

  @override
  State<_ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<_ProductsView> {
  String _query = '';
  int _page = 0;

  List<Product> get _filtered {
    final text = _query.trim().toLowerCase();
    if (text.isEmpty) return widget.products;
    return [
      for (final p in widget.products)
        if (p.name.toLowerCase().contains(text) ||
            (p.code?.toLowerCase().contains(text) ?? false) ||
            p.category.label.toLowerCase().contains(text))
          p,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final pages = filtered.isEmpty
        ? 1
        : (filtered.length / productsPageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final start = page * productsPageSize;
    final shown = filtered.skip(start).take(productsPageSize).toList();
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, widget.bottomInset + 96),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1100 : 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('products-search'),
                  onChanged: (v) => setState(() {
                    _query = v;
                    _page = 0;
                  }),
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre, código o categoría…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.slate200),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Ningún producto coincide con la búsqueda.',
                      key: const Key('products-no-match'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  )
                else if (wide)
                  _ProductsTable(
                    products: shown,
                    onEdit: widget.onEdit,
                    onToggle: widget.onToggle,
                  )
                else
                  for (final product in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ProductTile(
                        product: product,
                        onEdit: widget.onEdit == null
                            ? null
                            : () => widget.onEdit!(product),
                        onToggle: widget.onToggle == null
                            ? null
                            : (active) => widget.onToggle!(product, active),
                      ),
                    ),
                if (filtered.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Text(
                          '${start + 1}–${start + shown.length} de '
                          '${filtered.length}',
                          key: const Key('products-range'),
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.slate500,
                          ),
                        ),
                        const Spacer(),
                        if (pages > 1) ...[
                          IconButton(
                            key: const Key('products-prev'),
                            tooltip: 'Anterior',
                            onPressed: page > 0
                                ? () => setState(() => _page = page - 1)
                                : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Text(
                            'Página ${page + 1} de $pages',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.slate500,
                            ),
                          ),
                          IconButton(
                            key: const Key('products-next'),
                            tooltip: 'Siguiente',
                            onPressed: page < pages - 1
                                ? () => setState(() => _page = page + 1)
                                : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductsTable extends StatelessWidget {
  const _ProductsTable({required this.products, this.onEdit, this.onToggle});

  final List<Product> products;
  final void Function(Product product)? onEdit;
  final void Function(Product product, bool active)? onToggle;

  @override
  Widget build(BuildContext context) {
    final head = AppTypography.bodySm.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.slate500,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        border: Border.all(color: AppColors.slate200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 1000),
            child: DataTable(
              showCheckboxColumn: false,
              headingRowHeight: 40,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 52,
              columnSpacing: 24,
              columns: [
                DataColumn(label: Text('Código', style: head)),
                DataColumn(label: Text('Producto', style: head)),
                DataColumn(label: Text('Categoría', style: head)),
                DataColumn(label: Text('Unidad', style: head)),
                DataColumn(label: Text('Precio', style: head), numeric: true),
                DataColumn(label: Text('Activo', style: head)),
                DataColumn(label: Text('', style: head)),
              ],
              rows: [
                for (final p in products)
                  DataRow(
                    onSelectChanged: onEdit == null ? null : (_) => onEdit!(p),
                    cells: [
                      DataCell(
                        Text(p.code ?? '—', style: AppTypography.bodySm),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              p.category.icon,
                              size: 18,
                              color: p.isActive
                                  ? p.category.color
                                  : AppColors.slate400,
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 280),
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySm.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: p.isActive
                                      ? AppColors.onSurface
                                      : AppColors.slate400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        Text(p.category.label, style: AppTypography.bodySm),
                      ),
                      DataCell(
                        Text(p.unit.abbreviation, style: AppTypography.bodySm),
                      ),
                      DataCell(
                        Text(
                          AppFormatters.cop(p.price),
                          style: AppTypography.bodySm.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      DataCell(
                        Switch(
                          key: Key('product-active-${p.id}'),
                          value: p.isActive,
                          onChanged: onToggle == null
                              ? null
                              : (active) => onToggle!(p, active),
                        ),
                      ),
                      DataCell(
                        IconButton(
                          key: Key('product-edit-${p.id}'),
                          tooltip: 'Editar producto',
                          onPressed: onEdit == null ? null : () => onEdit!(p),
                          icon: const Icon(Icons.edit_rounded, size: 20),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, this.onEdit, this.onToggle});

  final Product product;
  final VoidCallback? onEdit;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final active = product.isActive;
    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: active ? product.category.tint : AppColors.slate100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  product.category.icon,
                  size: 20,
                  color: active ? product.category.color : AppColors.slate400,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: AppTypography.bodyMd.copyWith(
                        fontWeight: FontWeight.w700,
                        color: active
                            ? AppColors.onSurface
                            : AppColors.slate400,
                      ),
                    ),
                    Text(
                      [
                        ?product.code,
                        '${AppFormatters.cop(product.price)} / ${product.unit.abbreviation}',
                        if (!active) 'Desactivado',
                      ].join(' · '),
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  key: Key('product-edit-${product.id}'),
                  tooltip: 'Editar producto',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded, size: 20),
                ),
              Tooltip(
                message: active ? 'Dejar de vender' : 'Volver a vender',
                child: Switch(
                  key: Key('product-active-${product.id}'),
                  value: active,
                  onChanged: onToggle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    required this.onSave,
    this.units = const [],
    this.product,
  });

  final Product? product;

  /// Unidades activas del catálogo; vacío = no se pudo cargar (queda "Unidad").
  final List<CatalogPresentationUnit> units;
  final Future<String?> Function(ProductDraft draft) onSave;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _price = TextEditingController(
    text: switch (widget.product) {
      final p? => CopInputFormatter.format(p.price),
      null => '',
    },
  );
  late final _code = TextEditingController(text: widget.product?.code);
  late var _category = widget.product?.category ?? ProductCategory.otro;

  /// Las activas, más la que ya tiene el producto aunque se haya desactivado.
  late final List<CatalogPresentationUnit> _units = [
    ...widget.units,
    if (widget.product?.unit case final unit?
        when unit.id.isNotEmpty && widget.units.every((u) => u.id != unit.id))
      unit,
  ];
  late String? _unitId = switch (widget.product?.unit.id) {
    final id? when id.isNotEmpty => id,
    _ => _units.where((u) => u.code == 'UNIDAD').firstOrNull?.id,
  };

  /// Mientras no la elijan a mano, la categoría sigue al nombre.
  late var _categoryTouched = widget.product != null;
  bool _saving = false;
  String? _error;

  void _onNameChanged(String name) {
    if (_categoryTouched) return;
    final guess = ProductCategory.guess(name);
    if (guess != _category) setState(() => _category = guess);
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave((
      id: widget.product?.id,
      name: _name.text,
      category: _category,
      price: CopInputFormatter.parse(_price.text),
      code: _code.text,
      unitId: _unitId,
    ));
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        widget.product == null ? 'Nuevo producto' : 'Editar producto',
      ),
      // Con las categorías no cabe en celulares pequeños: se desplaza.
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('product-name'),
              controller: _name,
              autofocus: widget.product == null,
              maxLength: Product.maxName,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                hintText: 'Ej. Agua 600 ml',
              ),
              onChanged: _onNameChanged,
            ),
            const SizedBox(height: 4),
            Text(
              'Categoría',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.slate500,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final category in ProductCategory.values)
                  ChoiceChip(
                    key: Key('category-${category.apiCode}'),
                    avatar: Icon(
                      category.icon,
                      size: 16,
                      color: category.color,
                    ),
                    label: Text(category.label),
                    selected: _category == category,
                    onSelected: (_) => setState(() {
                      _category = category;
                      _categoryTouched = true;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_units.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                key: const Key('product-unit'),
                initialValue: _unitId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unidad de presentación',
                  helperText: 'Cómo se mide: unidad, litro, kg…',
                ),
                items: [
                  for (final unit in _units)
                    DropdownMenuItem(
                      value: unit.id,
                      child: Text('${unit.name} (${unit.abbreviation})'),
                    ),
                ],
                onChanged: (id) => setState(() => _unitId = id),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              key: const Key('product-code'),
              controller: _code,
              maxLength: Product.maxCode,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._-]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Código',
                hintText: 'Automático (P-0001)',
                helperText: 'Opcional: tu código interno del producto',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('product-price'),
              controller: _price,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CopInputFormatter(),
              ],
              decoration: const InputDecoration(
                labelText: 'Precio por unidad de presentación',
                prefixText: r'$ ',
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 8),
              Text(
                error,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.statusDue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('product-save'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}
