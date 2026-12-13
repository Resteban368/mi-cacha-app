import '../../../../core/usecase/usecase.dart';
import '../entities/cash_limit.dart';
import '../repositories/cash_limit_repository.dart';

class GetCashLimit implements UseCase<CashLimit, NoParams> {
  const GetCashLimit(this._repository);

  final CashLimitRepository _repository;

  @override
  Future<CashLimit> call(NoParams _) => _repository.get();
}

class SaveCashLimit implements UseCase<CashLimit, CashLimit> {
  const SaveCashLimit(this._repository);

  final CashLimitRepository _repository;

  @override
  Future<CashLimit> call(CashLimit params) {
    final limit = params.limit;
    if (limit != null &&
        (limit < CashLimit.minLimit || limit > CashLimit.maxLimit)) {
      throw ArgumentError(
        'El tope debe ser de al menos \$1.000 y no pasar de \$1.000.000.000.',
      );
    }
    if (params.warnPercent < 1 || params.warnPercent > 99) {
      throw ArgumentError('El aviso debe estar entre 1% y 99%.');
    }
    return _repository.save(params);
  }
}
