import 'package:equatable/equatable.dart';

import 'cash_session.dart';

/// Cómo terminó un turno de cajero.
enum CashShiftCloseType {
  /// Entrega la caja a otro cajero: la caja sigue abierta.
  parcial('PARCIAL', 'Entrega de turno'),

  /// Cierra la caja del todo.
  total('FINAL', 'Cierre de caja');

  const CashShiftCloseType(this.apiCode, this.label);

  final String apiCode;
  final String label;

  static CashShiftCloseType? fromApi(String? code) => switch (code) {
    'PARCIAL' => parcial,
    'FINAL' => total,
    _ => null,
  };
}

/// Turno de un cajero en una caja: arranca con una base (o con lo que contó
/// el turno anterior si es un relevo) y termina con su arqueo.
class CashShift extends Equatable {
  const CashShift({
    required this.id,
    required this.sessionId,
    required this.registerId,
    required this.registerName,
    required this.employeeName,
    required this.openingCash,
    required this.openedAt,
    required this.expectedCash,
    this.closedAt,
    this.closeType,
    this.note,
    this.methods = const [],
    this.collected = 0,
    this.countedCash,
    this.difference,
    this.expenses = const [],
    this.expensesTotal = 0,
    this.cashExpensesTotal = 0,
    this.movements = const [],
    this.cashInTotal = 0,
    this.cashOutTotal = 0,
  });

  final String id;
  final String sessionId;
  final String registerId;
  final String registerName;
  final String employeeName;
  final int openingCash;
  final DateTime openedAt;
  final DateTime? closedAt;
  final CashShiftCloseType? closeType;
  final String? note;

  /// Cobrado por método en este turno, de mayor a menor.
  final List<CashMethodTotal> methods;
  final int collected;

  /// Base + cobrado en efectivo + ingresos − pagos en efectivo − retiros.
  final int expectedCash;

  /// `null` mientras el turno sigue abierto.
  final int? countedCash;

  /// Contado − esperado: negativo = faltante.
  final int? difference;
  final List<CashExpense> expenses;
  final int expensesTotal;
  final int cashExpensesTotal;
  final List<CashMovement> movements;
  final int cashInTotal;
  final int cashOutTotal;

  bool get isOpen => closedAt == null;

  /// Cobros en efectivo del turno.
  int get cashCollected => methods
      .where((m) => m.code == 'EFECTIVO')
      .fold(0, (s, m) => s + m.amount);

  @override
  List<Object?> get props => [
    id,
    sessionId,
    registerId,
    registerName,
    employeeName,
    openingCash,
    openedAt,
    closedAt,
    closeType,
    note,
    methods,
    collected,
    expectedCash,
    countedCash,
    difference,
    expenses,
    expensesTotal,
    cashExpensesTotal,
    movements,
    cashInTotal,
    cashOutTotal,
  ];
}
