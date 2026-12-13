import 'package:equatable/equatable.dart';

import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';
import '../../../../core/utils/formatters.dart';

/// Categoría de un producto (fija en la plataforma): define su ícono.
enum ProductCategory {
  agua('AGUA', 'Agua'),
  bebida('BEBIDA', 'Bebida'),
  hidratante('HIDRATANTE', 'Hidratante'),
  cerveza('CERVEZA', 'Cerveza'),
  snack('SNACK', 'Snack'),
  comida('COMIDA', 'Comida'),
  alquiler('ALQUILER', 'Alquiler'),
  otro('OTRO', 'Otro');

  const ProductCategory(this.apiCode, this.label);

  /// Valor exacto que envía y recibe la API.
  final String apiCode;
  final String label;

  static ProductCategory fromApi(String? code) =>
      values.firstWhere((c) => c.apiCode == code, orElse: () => otro);

  static const _hints = {
    hidratante: ['gatorade', 'powerade', 'hidratante', 'electrolit', 'suero'],
    agua: ['agua', 'brisa', 'cristal'],
    cerveza: [
      'cerveza',
      'poker',
      'aguila',
      'águila',
      'club colombia',
      'corona',
    ],
    bebida: [
      'gaseosa',
      'coca',
      'pepsi',
      'jugo',
      'té',
      'pony',
      'postobon',
      'soda',
    ],
    snack: ['papas', 'mani', 'maní', 'galleta', 'chocolate', 'snack', 'dulce'],
    comida: ['empanada', 'perro', 'hamburguesa', 'pizza', 'arepa', 'sandwich'],
    alquiler: [
      'alquiler',
      'peto',
      'balón',
      'balon',
      'raqueta',
      'pelota',
      'guayo',
    ],
  };

  /// Categoría probable según el nombre ("Gatorade 500 ml" → hidratante).
  static ProductCategory guess(String name) {
    final text = name.toLowerCase();
    for (final MapEntry(:key, :value) in _hints.entries) {
      if (value.any(text.contains)) return key;
    }
    return otro;
  }
}

/// Producto que el negocio vende por unidad (agua, bebida hidratante,
/// alquiler de petos…). No se borra: se desactiva.
class Product extends Equatable {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.code,
    this.unit = CatalogPresentationUnit.unidad,
    this.category = ProductCategory.otro,
    this.isActive = true,
    this.sold = 0,
    this.trackStock = false,
    this.stock = 0,
    this.minStock,
  });

  static const maxName = 60;

  /// Código interno: letras, números, punto, guion y guion bajo (hasta 30).
  static final codePattern = RegExp(r'^[A-Z0-9][A-Z0-9._-]{0,29}$');
  static const maxCode = 30;

  final String id;

  /// Código interno (SKU); la API lo genera (`P-0001`) si no se escribe.
  final String? code;
  final String name;

  /// Unidad de presentación (unidad, litro, kg…).
  final CatalogPresentationUnit unit;
  final ProductCategory category;

  /// Precio por unidad en pesos colombianos (COP), sin decimales.
  final int price;
  final bool isActive;

  /// Cantidad vendida en los últimos 30 días.
  final double sold;

  /// Inventario: si se controlan sus existencias, cuántas hay y el mínimo
  /// para la alerta (`null` = sin alerta).
  final bool trackStock;
  final double stock;
  final double? minStock;

  /// `2,5 kg`, `24 und`.
  String quantityText(double value) =>
      '${AppFormatters.qty(value)} ${unit.abbreviation}';

  /// Como [quantityText] pero sin "und" cuando es la unidad por defecto
  /// (`24`, `2,5 kg`): para listas donde "und" sobra.
  String quantityShort(double value) =>
      unit.code == 'UNIDAD' ? AppFormatters.qty(value) : quantityText(value);

  /// Existencias con su unidad.
  String get stockText => quantityText(stock);

  bool get isOut => trackStock && stock <= 0;

  /// Sin unidades o en el mínimo.
  bool get isLow =>
      trackStock && (stock <= 0 || (minStock != null && stock <= minStock!));

  @override
  List<Object?> get props => [
    id,
    code,
    unit,
    name,
    category,
    price,
    isActive,
    sold,
    trackStock,
    stock,
    minStock,
  ];
}
