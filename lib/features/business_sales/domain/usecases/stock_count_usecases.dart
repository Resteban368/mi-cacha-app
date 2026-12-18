import '../../../../core/usecase/usecase.dart';
import '../entities/inventory.dart';
import '../entities/stock_count.dart';
import '../repositories/stock_count_repository.dart';

typedef StockCountsParams = ({
  StockCountStatus? status,
  int page,
  int pageSize,
});

class GetStockCounts
    implements
        UseCase<({List<StockCount> items, int total}), StockCountsParams> {
  const GetStockCounts(this._repository);

  final StockCountRepository _repository;

  @override
  Future<({List<StockCount> items, int total})> call(
    StockCountsParams params,
  ) => _repository.list(
    status: params.status,
    page: params.page,
    pageSize: params.pageSize,
  );
}

class GetStockCount implements UseCase<StockCount, String> {
  const GetStockCount(this._repository);

  final StockCountRepository _repository;

  @override
  Future<StockCount> call(String id) => _repository.detail(id);
}

typedef StartStockCountParams = ({String? name, String? note});

class StartStockCount implements UseCase<StockCount, StartStockCountParams> {
  const StartStockCount(this._repository);

  final StockCountRepository _repository;

  static const maxName = 100;

  @override
  Future<StockCount> call(StartStockCountParams params) {
    final name = params.name?.trim();
    if (name != null && name.length > maxName) {
      throw ArgumentError('El nombre admite hasta $maxName caracteres.');
    }
    return _repository.start(
      name: name == null || name.isEmpty ? null : name,
      note: params.note?.trim().isEmpty ?? true ? null : params.note!.trim(),
    );
  }
}

typedef SaveStockCountParams = ({String id, List<StockCountLine> lines});

class SaveStockCount implements UseCase<StockCount, SaveStockCountParams> {
  const SaveStockCount(this._repository);

  final StockCountRepository _repository;

  /// La API admite hasta 1000 líneas por petición.
  static const maxLines = 1000;

  @override
  Future<StockCount> call(SaveStockCountParams params) {
    if (params.lines.isEmpty) {
      throw ArgumentError('No hay nada que guardar.');
    }
    if (params.lines.any((l) => (l.countedStock ?? 0) < 0)) {
      throw ArgumentError('Lo contado no puede ser negativo.');
    }
    return _repository.save(params.id, params.lines);
  }
}

typedef ApproveStockCountParams = ({
  String id,
  StockAdjustmentReason reasonType,
});

class ApproveStockCount
    implements UseCase<StockCount, ApproveStockCountParams> {
  const ApproveStockCount(this._repository);

  final StockCountRepository _repository;

  @override
  Future<StockCount> call(ApproveStockCountParams params) =>
      _repository.approve(params.id, params.reasonType);
}

class CancelStockCount implements UseCase<StockCount, String> {
  const CancelStockCount(this._repository);

  final StockCountRepository _repository;

  @override
  Future<StockCount> call(String id) => _repository.cancel(id);
}
