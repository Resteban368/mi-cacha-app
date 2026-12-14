import 'package:equatable/equatable.dart';

import 'payment.dart';

/// Una parte de un pago dividido: cuánto se paga con cada método.
class PaymentLine extends Equatable {
  const PaymentLine({
    required this.method,
    required this.amount,
    this.reference,
  });

  final PaymentMethod method;

  /// Valor en pesos colombianos (COP), sin decimales.
  final int amount;
  final String? reference;

  /// Cuánto suman las partes.
  static int sum(Iterable<PaymentLine> lines) =>
      lines.fold(0, (total, line) => total + line.amount);

  /// Lo que falta por repartir de [total] (negativo si se pasaron).
  static int remaining(int total, Iterable<PaymentLine> lines) =>
      total - sum(lines);

  /// Primer método que aún no se usó en [lines]; `null` si ya están todos.
  static PaymentMethod? nextMethod(Iterable<PaymentMethod> used) {
    for (final method in PaymentMethod.selectable) {
      if (!used.contains(method)) return method;
    }
    return null;
  }

  /// Mensaje de lo que impide confirmar el reparto, o `null` si está listo:
  /// cada parte con valor, sin repetir método y sumando exactamente [total].
  static String? validate(int total, List<PaymentLine> lines) {
    if (lines.isEmpty) return 'Agrega al menos un método de pago.';
    if (lines.any((line) => line.amount <= 0)) {
      return 'Cada método debe tener un valor mayor a cero.';
    }
    if (lines.map((line) => line.method).toSet().length != lines.length) {
      return 'Cada método puede usarse una sola vez.';
    }
    final left = remaining(total, lines);
    if (left > 0) return 'Falta repartir un valor.';
    if (left < 0) return 'Las partes superan el total.';
    return null;
  }

  @override
  List<Object?> get props => [method, amount, reference];
}
