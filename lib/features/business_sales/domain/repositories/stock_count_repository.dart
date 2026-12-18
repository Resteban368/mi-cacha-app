import '../entities/inventory.dart';
import '../entities/stock_count.dart';

abstract interface class StockCountRepository {
  /// Historial de conteos, el más reciente primero.
  Future<({List<StockCount> items, int total})> list({
    StockCountStatus? status,
    required int page,
    required int pageSize,
  });

  /// Conteo con todos sus productos.
  Future<StockCount> detail(String id);

  /// Abre un conteo con los productos que llevan control de stock.
  Future<StockCount> start({String? name, String? note});

  /// Guarda lo contado (puede ser por partes); no cambia el stock.
  Future<StockCount> save(String id, List<StockCountLine> lines);

  /// Aplica las diferencias de los contados al stock como ajustes.
  Future<StockCount> approve(String id, StockAdjustmentReason reasonType);

  /// Cierra el conteo sin cambiar el stock.
  Future<StockCount> cancel(String id);
}
