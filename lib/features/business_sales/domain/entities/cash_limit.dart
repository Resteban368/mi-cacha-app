import 'package:equatable/equatable.dart';

/// Qué tan llena está la caja respecto del tope de efectivo.
enum CashLimitLevel {
  /// Por debajo del porcentaje de aviso.
  ok,

  /// Ya pasó el porcentaje de aviso (p. ej. 90%) pero no llegó al tope.
  warning,

  /// Llegó o pasó el tope: no se aceptan más cobros en efectivo.
  reached,
}

/// Tope de efectivo del negocio (por caja o turno). Al acercarse avisa y al
/// llegar bloquea los cobros en efectivo hasta hacer una recogida (retiro).
class CashLimit extends Equatable {
  const CashLimit({this.limit, this.warnPercent = defaultWarnPercent});

  static const defaultWarnPercent = 90;

  /// Mínimo y máximo que acepta la API (en pesos).
  static const minLimit = 1000;
  static const maxLimit = 1000000000;

  /// Tope en pesos; `null` = sin tope.
  final int? limit;

  /// % del tope en que se avisa (1 a 99).
  final int warnPercent;

  bool get enabled => limit != null && limit! > 0;

  /// Nivel que tiene una caja con [cash] de efectivo. `ok` si no hay tope.
  CashLimitLevel levelFor(num cash) {
    if (!enabled) return CashLimitLevel.ok;
    if (cash >= limit!) return CashLimitLevel.reached;
    if (cash >= limit! * warnPercent / 100) return CashLimitLevel.warning;
    return CashLimitLevel.ok;
  }

  /// `cash / limit` en %, redondeado (puede pasar de 100). 0 sin tope.
  int percentFor(num cash) => enabled ? (cash / limit! * 100).round() : 0;

  /// Cuánto falta para el tope (0 si ya llegó o no hay tope).
  int remainingFor(num cash) =>
      enabled ? (limit! - cash).clamp(0, limit!).round() : 0;

  @override
  List<Object?> get props => [limit, warnPercent];
}
