import '../entities/cash_limit.dart';

abstract interface class CashLimitRepository {
  /// El tope configurado del negocio.
  Future<CashLimit> get();

  /// Fija el tope (`limit` null lo quita) y el % de aviso.
  Future<CashLimit> save(CashLimit limit);
}
