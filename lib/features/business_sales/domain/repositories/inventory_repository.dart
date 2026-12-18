import '../entities/inventory.dart';
import '../entities/inventory_import.dart';
import '../entities/inventory_report.dart';

abstract interface class InventoryRepository {
  Future<InventoryOverview> overview();

  /// Entrada de mercancía: suma al stock y recalcula el costo promedio con
  /// [unitCost].
  Future<StockMovement> addEntry({
    required String productId,
    required double quantity,
    required int unitCost,
    String? supplierId,
    String? note,
  });

  /// Ajuste de un producto: deja el stock en [stock], con su [reasonType]
  /// (conteo, rotura, vencido…) y el detalle en [reason].
  Future<StockMovement> adjust({
    required String productId,
    required double stock,
    required String reason,
    required StockAdjustmentReason reasonType,
  });

  /// Activa o no el control de stock de un producto y su mínimo de alerta.
  Future<void> configure({
    required String productId,
    required bool trackStock,
    double? minStock,
  });

  /// Valor actual del inventario, por categoría.
  Future<InventoryValuation> valuation();

  /// Variación de existencias entre dos días (incluidos), de un producto o
  /// de todos los que llevan control de stock.
  Future<InventoryVariation> variation({
    required DateTime from,
    required DateTime to,
    String? productId,
  });

  /// Descarga el informe de saldo o de valoración en PDF o Excel.
  /// [includeSalePrice] solo aplica a la valoración.
  Future<InventoryReportFile> report({
    required InventoryReportType type,
    required InventoryReportFormat format,
    bool includeSalePrice = false,
  });

  /// Plantilla de Excel para cargar productos nuevos.
  Future<InventoryReportFile> importTemplate();

  /// Revisa el Excel sin guardar nada.
  Future<InventoryImportPreview> previewImport(InventoryImportFile file);

  /// Crea los productos del Excel (todo o nada).
  Future<InventoryImportResult> commitImport(InventoryImportFile file);

  /// Historial (de un producto o de todos), más reciente primero.
  Future<({List<StockMovement> items, int total})> movements({
    String? productId,
    required int page,
    required int pageSize,
  });
}
