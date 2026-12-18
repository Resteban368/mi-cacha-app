import '../../../../core/usecase/usecase.dart';
import '../entities/inventory.dart';
import '../entities/inventory_import.dart';
import '../entities/inventory_report.dart';
import '../repositories/inventory_repository.dart';

class GetInventory implements UseCase<InventoryOverview, NoParams> {
  const GetInventory(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryOverview> call(NoParams _) => _repository.overview();
}

typedef StockEntryParams = ({
  String productId,
  double quantity,
  int unitCost,
  String? supplierId,
  String? note,
});

/// Entrada de mercancía (compra).
class AddStockEntry implements UseCase<StockMovement, StockEntryParams> {
  const AddStockEntry(this._repository);

  final InventoryRepository _repository;

  static const maxUnits = 100000;

  @override
  Future<StockMovement> call(StockEntryParams params) {
    if (params.quantity <= 0) {
      throw ArgumentError('Escribe qué cantidad entra.');
    }
    if (params.quantity > maxUnits) {
      throw ArgumentError('Máximo $maxUnits por entrada.');
    }
    if (params.unitCost < 0) {
      throw ArgumentError('El costo no puede ser negativo.');
    }
    return _repository.addEntry(
      productId: params.productId,
      quantity: params.quantity,
      unitCost: params.unitCost,
      supplierId: params.supplierId,
      note: params.note,
    );
  }
}

typedef StockAdjustParams = ({
  String productId,
  double stock,
  String reason,

  /// `null` se toma como conteo físico.
  StockAdjustmentReason? reasonType,
});

/// Ajuste por conteo físico.
class AdjustStock implements UseCase<StockMovement, StockAdjustParams> {
  const AdjustStock(this._repository);

  final InventoryRepository _repository;

  @override
  Future<StockMovement> call(StockAdjustParams params) {
    if (params.stock < 0) {
      throw ArgumentError('El stock no puede ser negativo.');
    }
    if (params.reason.trim().length < 2) {
      throw ArgumentError('Escribe el motivo del ajuste.');
    }
    return _repository.adjust(
      productId: params.productId,
      stock: params.stock,
      reason: params.reason,
      reasonType: params.reasonType ?? StockAdjustmentReason.conteo,
    );
  }
}

typedef StockConfigParams = ({
  String productId,
  bool trackStock,
  double? minStock,
});

/// Control de stock de un producto y su alerta de stock bajo.
class ConfigureStock implements UseCase<void, StockConfigParams> {
  const ConfigureStock(this._repository);

  final InventoryRepository _repository;

  @override
  Future<void> call(StockConfigParams params) {
    if ((params.minStock ?? 0) < 0) {
      throw ArgumentError('El mínimo no puede ser negativo.');
    }
    return _repository.configure(
      productId: params.productId,
      trackStock: params.trackStock,
      minStock: params.minStock,
    );
  }
}

typedef StockMovementsParams = ({String? productId, int page, int pageSize});

class GetStockMovements
    implements
        UseCase<
          ({List<StockMovement> items, int total}),
          StockMovementsParams
        > {
  const GetStockMovements(this._repository);

  final InventoryRepository _repository;

  @override
  Future<({List<StockMovement> items, int total})> call(
    StockMovementsParams params,
  ) => _repository.movements(
    productId: params.productId,
    page: params.page,
    pageSize: params.pageSize,
  );
}

class GetInventoryValuation implements UseCase<InventoryValuation, NoParams> {
  const GetInventoryValuation(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryValuation> call(NoParams _) => _repository.valuation();
}

typedef InventoryVariationParams = ({
  DateTime from,
  DateTime to,
  String? productId,
});

/// Variación de existencias en un rango de días.
class GetInventoryVariation
    implements UseCase<InventoryVariation, InventoryVariationParams> {
  const GetInventoryVariation(this._repository);

  final InventoryRepository _repository;

  /// La API agrupa por día; un rango mayor sería lento de leer en pantalla.
  static const maxDays = 366;

  @override
  Future<InventoryVariation> call(InventoryVariationParams params) {
    final from = DateTime(params.from.year, params.from.month, params.from.day);
    final to = DateTime(params.to.year, params.to.month, params.to.day);
    if (to.isBefore(from)) {
      throw ArgumentError('La fecha final es anterior a la inicial.');
    }
    if (to.difference(from).inDays >= maxDays) {
      throw ArgumentError('Elige un rango de hasta un año.');
    }
    return _repository.variation(
      from: from,
      to: to,
      productId: params.productId,
    );
  }
}

typedef InventoryReportParams = ({
  InventoryReportType type,
  InventoryReportFormat format,
  bool includeSalePrice,
});

/// Descarga el informe de inventario (saldo o valoración) en PDF o Excel.
class DownloadInventoryReport
    implements UseCase<InventoryReportFile, InventoryReportParams> {
  const DownloadInventoryReport(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryReportFile> call(InventoryReportParams params) =>
      _repository.report(
        type: params.type,
        format: params.format,
        // El precio de venta solo existe en la valoración.
        includeSalePrice:
            params.includeSalePrice &&
            params.type == InventoryReportType.valuation,
      );
}

/// Descarga la plantilla de Excel para cargar productos.
class DownloadImportTemplate implements UseCase<InventoryReportFile, NoParams> {
  const DownloadImportTemplate(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryReportFile> call(NoParams _) => _repository.importTemplate();
}

/// Revisa el Excel: filas válidas y errores, sin guardar nada.
class PreviewInventoryImport
    implements UseCase<InventoryImportPreview, InventoryImportFile> {
  const PreviewInventoryImport(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryImportPreview> call(InventoryImportFile file) =>
      _repository.previewImport(file);
}

/// Crea los productos nuevos del Excel.
class CommitInventoryImport
    implements UseCase<InventoryImportResult, InventoryImportFile> {
  const CommitInventoryImport(this._repository);

  final InventoryRepository _repository;

  @override
  Future<InventoryImportResult> call(InventoryImportFile file) =>
      _repository.commitImport(file);
}
