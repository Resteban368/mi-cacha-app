import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/cop_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/cash_register.dart';
import '../../domain/entities/cash_session.dart';
import '../../domain/entities/cash_shift.dart';
import '../../domain/entities/employee.dart';
import '../bloc/cash_registers_cubit.dart';
import 'cash_receipt.dart';
import 'cash_limit_widgets.dart';
import 'cash_widgets.dart';
import 'pin_entry_dialog.dart';

/// Fondo oscuro, igual al de la franja de la caja única.
const _ink = Color(0xFF0F172A);
const _inkRaised = Color(0xFF1E293B);
const _inkBorder = Color(0xFF334155);

/// Un turno cerrado con la forma de un cierre de caja, para reutilizar el
/// historial y el comprobante.
CashSession shiftAsSession(CashShift shift) => CashSession(
  id: shift.id,
  openingCash: shift.openingCash,
  openedAt: shift.openedAt,
  openedByName: shift.employeeName,
  closedAt: shift.closedAt,
  closedByName: switch (shift.closeType) {
    final type? => '${shift.employeeName} · ${type.label}',
    null => shift.employeeName,
  },
  closingNote: shift.note,
  expectedCash: shift.expectedCash,
  countedCash: shift.countedCash,
  difference: shift.difference,
  methods: shift.methods,
  collected: shift.collected,
  expenses: shift.expenses,
  expensesTotal: shift.expensesTotal,
  cashExpensesTotal: shift.cashExpensesTotal,
  movements: shift.movements,
  cashInTotal: shift.cashInTotal,
  cashOutTotal: shift.cashOutTotal,
  businessName: shift.registerName,
);

/// Cajas con cajero: una pestaña por caja con su turno en vivo. Reemplaza a
/// [CashBanner] en los negocios que tienen cajas configuradas.
class CashRegistersPanel extends StatelessWidget {
  const CashRegistersPanel({super.key, this.onChanged});

  /// Cambió un turno (se abrió, se entregó o se cerró).
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CashRegistersCubit, CashRegistersState>(
      builder: (context, state) {
        final active = state.active;
        final selected = state.selected;
        return Column(
          key: const Key('registers-panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PanelHeader(registerId: selected?.register.id),
                  const SizedBox(height: 14),
                  if (state.load == RegistersLoad.failure && active.isEmpty)
                    Text(
                      'No pudimos cargar las cajas. Desliza para actualizar.',
                      style: AppTypography.bodySm.copyWith(
                        color: const Color(0xFFCBD5E1),
                      ),
                    )
                  else if (active.isEmpty)
                    Text(
                      'No hay cajas activas. Actívalas o crea una en '
                      '“Administrar cajas”.',
                      style: AppTypography.bodySm.copyWith(
                        color: const Color(0xFFCBD5E1),
                      ),
                    )
                  else ...[
                    _RegisterTabs(
                      registers: active,
                      currents: state.currents,
                      selectedId: state.selectedId,
                      deviceId: state.deviceRegisterId,
                    ),
                    if (selected != null) ...[
                      const SizedBox(height: 16),
                      _RegisterStatus(current: selected, onChanged: onChanged),
                    ],
                  ],
                ],
              ),
            ),
            if (selected?.activeShift case final shift?) ...[
              const SizedBox(height: 12),
              _ShiftDetail(shift: shift),
            ],
          ],
        );
      },
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.registerId});

  final String? registerId;

  Future<void> _history(BuildContext context) {
    final cubit = context.read<CashRegistersCubit>();
    final id = registerId;
    final name = id == null ? null : cubit.state.currents[id]?.register.name;
    return showCashHistoryDialog(
      context,
      title: name == null ? 'Cierres de las cajas' : 'Cierres de $name',
      onReport: (ids) async => shareCashReport(await cubit.report(ids)),
      loadPage: (page) async {
        final result = await cubit.history(page, registerId: id);
        return (
          items: [
            for (final session in result.items)
              for (final shift in session.shifts)
                if (!shift.isOpen) shiftAsSession(shift),
          ],
          hasMore: page * CashRegistersCubit.historyPageSize < result.total,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = WriteAccessScope.canWrite(context);
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.brandTeal.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.brandTeal.withValues(alpha: 0.5),
            ),
          ),
          child: const Icon(
            Icons.point_of_sale_rounded,
            color: AppColors.accentLimeSignal,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cajas',
                style: AppTypography.labelLg.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'El cajero escribe su cédula y PIN al abrir el turno: pagos e '
                'ingresos no lo piden otra vez. Entregar y cerrar sí.',
                style: AppTypography.bodySm.copyWith(
                  color: const Color(0xFFCBD5E1),
                ),
              ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          key: const Key('registers-menu'),
          tooltip: 'Más opciones',
          iconColor: Colors.white,
          onSelected: (value) => switch (value) {
            'history' => _history(context),
            'admin' => context.go(AppRoutes.businessRegistersAdmin),
            'limit' => showCashLimitDialog(context),
            _ => null,
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'history',
              child: ListTile(
                leading: Icon(Icons.history_rounded),
                title: Text('Historial de cierres'),
              ),
            ),
            if (canWrite && maybeCashLimitCubit(context) != null)
              const PopupMenuItem(
                value: 'limit',
                child: ListTile(
                  leading: Icon(Icons.savings_outlined),
                  title: Text('Tope de caja'),
                  subtitle: Text('Avisa y frena los cobros en efectivo'),
                ),
              ),
            if (canWrite)
              const PopupMenuItem(
                value: 'admin',
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Cajas y cajeros'),
                  subtitle: Text('Crear cajas, cajeros y PIN'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Estado de una caja: color del punto y texto corto.
(Color, String) _statusOf(CashRegisterCurrent? current) => switch (current) {
  CashRegisterCurrent(activeShift: final shift?) => (
    AppColors.emerald600,
    shift.employeeName,
  ),
  CashRegisterCurrent(waitingForPickup: true) => (
    AppColors.amber500,
    'Esperando relevo',
  ),
  _ => (AppColors.slate400, 'Cerrada'),
};

/// Pestañas de las cajas activas.
class _RegisterTabs extends StatelessWidget {
  const _RegisterTabs({
    required this.registers,
    required this.currents,
    required this.selectedId,
    this.deviceId,
  });

  final List<CashRegister> registers;
  final Map<String, CashRegisterCurrent> currents;
  final String? selectedId;

  /// Caja asignada a este equipo.
  final String? deviceId;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final register in registers) ...[
            _RegisterTab(
              register: register,
              current: currents[register.id],
              selected: register.id == selectedId,
              isDevice: register.id == deviceId,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _RegisterTab extends StatelessWidget {
  const _RegisterTab({
    required this.register,
    required this.current,
    required this.selected,
    this.isDevice = false,
  });

  final CashRegister register;
  final CashRegisterCurrent? current;
  final bool selected;
  final bool isDevice;

  @override
  Widget build(BuildContext context) {
    final (dot, status) = _statusOf(current);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? Colors.white : _inkRaised,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('register-tab-${register.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.read<CashRegistersCubit>().select(register.id),
          child: Container(
            constraints: const BoxConstraints(minWidth: 120, minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? Colors.white : _inkBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      register.name,
                      style: AppTypography.labelLg.copyWith(
                        color: selected ? AppColors.slate900 : Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isDevice) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Los cobros de este equipo van aquí',
                        child: Icon(
                          Icons.desktop_windows_outlined,
                          key: Key('register-device-${register.id}'),
                          size: 14,
                          color: selected
                              ? AppColors.brandTealDeep
                              : AppColors.accentLimeSignal,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      status,
                      style: AppTypography.labelSm.copyWith(
                        color: selected
                            ? AppColors.slate600
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Qué pasa en la caja elegida y lo que se puede hacer.
class _RegisterStatus extends StatelessWidget {
  const _RegisterStatus({required this.current, this.onChanged});

  final CashRegisterCurrent current;
  final VoidCallback? onChanged;

  String get _registerId => current.register.id;

  /// Cédula y PIN del cajero. Con [reuse], si ya se identificó en este turno
  /// no se vuelve a pedir; abrir, entregar y cerrar siempre lo piden.
  Future<EmployeeCredentials?> _who(
    BuildContext context,
    String action, {
    bool reuse = false,
  }) {
    if (!ensureCanWrite(context)) return Future.value();
    if (reuse) {
      final known = context.read<CashRegistersCubit>().identity(_registerId);
      if (known != null) return Future.value(known);
    }
    return showPinEntryDialog(
      context,
      title: '$action · ${current.register.name}',
      message: reuse
          ? 'Lo pedimos una vez: los pagos e ingresos siguientes de este '
                'turno no lo vuelven a pedir.'
          : null,
    );
  }

  void _snack(ScaffoldMessengerState messenger, String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _open(BuildContext context) async {
    final cubit = context.read<CashRegistersCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final pickup = current.waitingForPickup;
    final who = await _who(context, pickup ? 'Retomar turno' : 'Abrir caja');
    if (who == null || !context.mounted) return;
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _OpenShiftDialog(
        registerName: current.register.name,
        pickup: pickup,
        onSubmit: (openingCash, note) => cubit.openShift(
          _registerId,
          who,
          openingCash: openingCash,
          note: note,
        ),
      ),
    );
    if (done != true) return;
    onChanged?.call();
    _snack(
      messenger,
      pickup
          ? 'Turno retomado en ${current.register.name}.'
          : '${current.register.name} abierta.',
    );
  }

  Future<void> _close(
    BuildContext context,
    CashShift shift,
    CashShiftCloseType type,
  ) async {
    final cubit = context.read<CashRegistersCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final who = await _who(context, type.label);
    if (who == null || !context.mounted) return;
    final closed = await showDialog<CashShift>(
      context: context,
      builder: (_) => _CloseShiftDialog(
        shift: shift,
        type: type,
        onSubmit: (counted, note) => cubit.closeShift(
          _registerId,
          who,
          countedCash: counted,
          closeType: type,
          note: note,
        ),
      ),
    );
    if (closed == null || !context.mounted) return;
    onChanged?.call();
    final (label, _) = differenceLabel(closed.difference ?? 0);
    _snack(
      messenger,
      type == CashShiftCloseType.parcial
          ? 'Turno entregado · $label. La caja espera al siguiente cajero.'
          : '${closed.registerName} cerrada · $label.',
    );
    await showCashReceipt(context, shiftAsSession(closed));
  }

  Future<void> _expense(BuildContext context) async {
    final cubit = context.read<CashRegistersCubit>();
    final who = await _who(context, 'Pago a proveedor', reuse: true);
    if (who == null || !context.mounted) return;
    await showExpenseFormDialog(
      context,
      loadSuppliers: cubit.activeSuppliers,
      createSupplier: cubit.createSupplier,
      onSubmit: (params) => cubit.addExpense(_registerId, who, params),
    );
  }

  /// Ingreso o retiro. El cajero lo hace con su PIN; el administrador puede
  /// hacer la recogida (retiro) sin PIN.
  Future<void> _movement(BuildContext context, {bool pickup = false}) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<CashRegistersCubit>();
    final actor = await showDialog<_MovementActor>(
      context: context,
      builder: (_) => _MovementActorDialog(
        title: pickup ? 'Recogida de dinero' : 'Ingreso o retiro',
        registerName: current.register.name,
      ),
    );
    if (actor == null || !context.mounted) return;
    if (actor == _MovementActor.admin) {
      await showMovementFormDialog(
        context,
        onlyWithdrawal: true,
        onSubmit: (params) => cubit.addMovement(_registerId, null, params),
      );
      return;
    }
    final who = await _who(
      context,
      pickup ? 'Recogida de dinero' : 'Ingreso o retiro',
      reuse: true,
    );
    if (who == null || !context.mounted) return;
    await showMovementFormDialog(
      context,
      onSubmit: (params) => cubit.addMovement(_registerId, who, params),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = WriteAccessScope.canWrite(context);
    final shift = current.activeShift;
    final light = AppTypography.bodySm.copyWith(color: const Color(0xFFCBD5E1));
    final text = switch (current) {
      CashRegisterCurrent(activeShift: final s?) =>
        'Turno de ${s.employeeName} desde las ${AppFormatters.time(s.openedAt)}'
            ' · Base ${AppFormatters.cop(s.openingCash)} · Efectivo esperado '
            '${AppFormatters.cop(s.expectedCash)}',
      CashRegisterCurrent(waitingForPickup: true) =>
        'Entregaron el turno: la caja sigue abierta y espera que otro '
            'cajero lo retome con su PIN.',
      _ =>
        'Caja cerrada. Ábrela con tu PIN y la base de efectivo para '
            'empezar a cobrar en ella.',
    };
    ButtonStyle outlined() => OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: _inkBorder),
      backgroundColor: _inkRaised,
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final primary = FilledButton.styleFrom(
      backgroundColor: AppColors.brandTeal,
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final identified = context.select<CashRegistersCubit, String?>(
      (cubit) => cubit.state.identities[_registerId],
    );
    final isDevice = context.select<CashRegistersCubit, bool>(
      (cubit) => cubit.state.deviceRegisterId == _registerId,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: light),
        if (shift != null && canWrite) ...[
          const SizedBox(height: 8),
          Row(
            key: const Key('register-identity'),
            children: [
              Icon(
                identified == null
                    ? Icons.badge_outlined
                    : Icons.verified_user_outlined,
                size: 16,
                color: identified == null
                    ? const Color(0xFF94A3B8)
                    : AppColors.accentLimeSignal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  identified == null
                      ? 'Los pagos e ingresos piden tu PIN una sola vez.'
                      : 'Identificado: $identified · sin pedir PIN en pagos e '
                            'ingresos',
                  style: AppTypography.labelSm.copyWith(
                    color: const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              if (identified != null)
                TextButton(
                  key: const Key('register-identity-clear'),
                  onPressed: () => context
                      .read<CashRegistersCubit>()
                      .forgetIdentity(_registerId),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Cambiar'),
                ),
            ],
          ),
        ],
        if (shift != null)
          CashLimitNotice(
            cash: shift.expectedCash,
            onPickup: () => _movement(context, pickup: true),
          ),
        if (canWrite) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (shift == null)
                FilledButton.icon(
                  key: const Key('register-open'),
                  onPressed: () => _open(context),
                  style: primary,
                  icon: Icon(
                    current.waitingForPickup
                        ? Icons.how_to_reg_outlined
                        : Icons.lock_open_rounded,
                    size: 18,
                  ),
                  label: Text(
                    current.waitingForPickup ? 'Retomar turno' : 'Abrir caja',
                  ),
                )
              else ...[
                OutlinedButton.icon(
                  key: const Key('register-expense'),
                  onPressed: () => _expense(context),
                  style: outlined(),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: const Text('Pago a proveedor'),
                ),
                OutlinedButton.icon(
                  key: const Key('register-movement'),
                  onPressed: () => _movement(context),
                  style: outlined(),
                  icon: const Icon(Icons.swap_vert_rounded, size: 18),
                  label: const Text('Ingreso / retiro'),
                ),
                OutlinedButton.icon(
                  key: const Key('register-handover'),
                  onPressed: () =>
                      _close(context, shift, CashShiftCloseType.parcial),
                  style: outlined(),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('Entregar turno'),
                ),
                FilledButton.icon(
                  key: const Key('register-close'),
                  onPressed: () =>
                      _close(context, shift, CashShiftCloseType.total),
                  style: primary,
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('Cerrar caja'),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 6),
        TextButton.icon(
          key: const Key('register-device-toggle'),
          onPressed: () => context.read<CashRegistersCubit>().assignToDevice(
            isDevice ? null : _registerId,
          ),
          style: TextButton.styleFrom(
            foregroundColor: isDevice
                ? AppColors.accentLimeSignal
                : const Color(0xFFCBD5E1),
            alignment: Alignment.centerLeft,
            visualDensity: VisualDensity.compact,
          ),
          icon: Icon(
            isDevice
                ? Icons.check_circle_outline_rounded
                : Icons.desktop_windows_outlined,
            size: 16,
          ),
          label: Text(
            isDevice
                ? 'Este equipo cobra en ${current.register.name} · Quitar'
                : 'Usar ${current.register.name} en este equipo',
          ),
        ),
      ],
    );
  }
}

/// Lo que lleva el turno en curso: cobros por método, pagos y movimientos.
class _ShiftDetail extends StatelessWidget {
  const _ShiftDetail({required this.shift});

  final CashShift shift;

  Future<void> _void(
    BuildContext context, {
    required String title,
    required Future<String?> Function(String reason) onVoid,
    required String done,
  }) async {
    if (!ensureCanWrite(context)) return;
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => CashReasonDialog(title: title),
    );
    if (reason == null) return;
    final error = await onVoid(reason);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error ?? done),
          backgroundColor: error == null ? null : AppColors.statusDue,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CashRegistersCubit>();
    final canWrite = WriteAccessScope.canWrite(context);
    final label = AppTypography.labelSm.copyWith(
      color: AppColors.slate500,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );
    Widget stat(String title, int value, {Color? color}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title.toUpperCase(), style: label),
        const SizedBox(height: 2),
        Text(
          AppFormatters.cop(value),
          style: AppTypography.headlineSm.copyWith(
            color: color ?? AppColors.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
    return Container(
      key: const Key('register-shift-detail'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'TURNO DE ${shift.employeeName.toUpperCase()} · '
            '${shift.registerName.toUpperCase()}',
            style: label,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              stat('Cobrado', shift.collected),
              stat(
                'Efectivo esperado',
                shift.expectedCash,
                color: AppColors.brandTeal,
              ),
              if (shift.expensesTotal > 0)
                stat('Pagos a proveedores', shift.expensesTotal),
              if (shift.cashInTotal > 0) stat('Ingresos', shift.cashInTotal),
              if (shift.cashOutTotal > 0) stat('Retiros', shift.cashOutTotal),
            ],
          ),
          if (shift.methods.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final m in shift.methods)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${m.name} · ${m.count} '
                        '${m.count == 1 ? 'cobro' : 'cobros'}',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.slate600,
                        ),
                      ),
                    ),
                    Text(
                      AppFormatters.cop(m.amount),
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              'Aún no hay cobros en este turno.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate400),
            ),
          ],
          if (shift.expenses.isNotEmpty) ...[
            const SizedBox(height: 14),
            CashExpensesList(
              expenses: shift.expenses,
              onVoid: !canWrite
                  ? null
                  : (expense) => _void(
                      context,
                      title: '¿Anular este pago?',
                      done: 'Pago anulado.',
                      onVoid: (reason) => cubit.voidExpense(
                        shift.registerId,
                        expense.id,
                        reason,
                      ),
                    ),
            ),
          ],
          if (shift.movements.isNotEmpty) ...[
            const SizedBox(height: 14),
            CashMovementsList(
              movements: shift.movements,
              onVoid: !canWrite
                  ? null
                  : (movement) => _void(
                      context,
                      title:
                          '¿Anular este ${movement.type.label.toLowerCase()}?',
                      done: '${movement.type.label} anulado.',
                      onVoid: (reason) => cubit.voidMovement(
                        shift.registerId,
                        movement.id,
                        reason,
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Abre la caja con base o retoma un turno entregado.
class _OpenShiftDialog extends StatefulWidget {
  const _OpenShiftDialog({
    required this.registerName,
    required this.pickup,
    required this.onSubmit,
  });

  final String registerName;

  /// Retoma un turno entregado: la base es lo que contó el anterior.
  final bool pickup;
  final Future<String?> Function(int? openingCash, String note) onSubmit;

  @override
  State<_OpenShiftDialog> createState() => _OpenShiftDialogState();
}

class _OpenShiftDialogState extends State<_OpenShiftDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!widget.pickup && _amount.text.trim().isEmpty) {
      setState(() => _error = 'Escribe la base de efectivo (puede ser 0).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      widget.pickup ? null : CopInputFormatter.parse(_amount.text),
      _note.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pickup = widget.pickup;
    final action = pickup ? 'Retomar turno' : 'Abrir caja';
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      title: Text('$action · ${widget.registerName}'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pickup
                  ? 'Empiezas con el efectivo que contó quien entregó el '
                        'turno. Si no cuadra con lo que recibes, anótalo.'
                  : 'Cuenta el efectivo con que empiezas (la base para dar '
                        'vueltas). Al cerrar se compara con lo que entró.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
            ),
            const SizedBox(height: 12),
            if (!pickup) ...[
              CashMoneyField(
                fieldKey: const Key('register-opening'),
                controller: _amount,
                label: 'Base de efectivo',
                autofocus: true,
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              key: const Key('register-open-note'),
              controller: _note,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
            if (_error case final error?)
              Text(
                error,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.statusDue,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('register-open-confirm'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : action),
        ),
      ],
    );
  }
}

/// Arqueo al entregar el turno (parcial) o cerrar la caja (final).
class _CloseShiftDialog extends StatefulWidget {
  const _CloseShiftDialog({
    required this.shift,
    required this.type,
    required this.onSubmit,
  });

  final CashShift shift;
  final CashShiftCloseType type;
  final Future<({CashShift? closed, String? error})> Function(
    int countedCash,
    String note,
  )
  onSubmit;

  @override
  State<_CloseShiftDialog> createState() => _CloseShiftDialogState();
}

class _CloseShiftDialogState extends State<_CloseShiftDialog> {
  final _counted = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_counted.text.trim().isEmpty) {
      setState(() => _error = 'Escribe el efectivo que contaste.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.onSubmit(
      CopInputFormatter.parse(_counted.text),
      _note.text,
    );
    if (!mounted) return;
    if (result.closed case final closed?) {
      Navigator.of(context).pop(closed);
    } else {
      setState(() {
        _saving = false;
        _error = result.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift;
    final handover = widget.type == CashShiftCloseType.parcial;
    final counted = _counted.text.trim().isEmpty
        ? null
        : CopInputFormatter.parse(_counted.text);
    final difference = counted == null ? null : counted - shift.expectedCash;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      title: Text('${widget.type.label} · ${shift.registerName}'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              handover
                  ? 'Cuenta el efectivo que entregas. La caja sigue abierta y '
                        'el siguiente cajero arranca con lo que cuentes.'
                  : 'Cuenta el efectivo de la caja. Al cerrarla, el próximo '
                        'turno tendrá que abrirla con una base nueva.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
            ),
            const SizedBox(height: 12),
            _Line('Cajero', shift.employeeName),
            _Line('Base', AppFormatters.cop(shift.openingCash)),
            _Line(
              'Cobrado en efectivo',
              AppFormatters.cop(shift.cashCollected),
            ),
            if (shift.cashExpensesTotal > 0)
              _Line(
                'Pagos en efectivo',
                '−${AppFormatters.cop(shift.cashExpensesTotal)}',
              ),
            if (shift.cashInTotal > 0)
              _Line('Ingresos', '+${AppFormatters.cop(shift.cashInTotal)}'),
            if (shift.cashOutTotal > 0)
              _Line('Retiros', '−${AppFormatters.cop(shift.cashOutTotal)}'),
            _Line(
              'Efectivo esperado',
              AppFormatters.cop(shift.expectedCash),
              strong: true,
            ),
            const SizedBox(height: 12),
            CashMoneyField(
              fieldKey: const Key('register-counted'),
              controller: _counted,
              label: 'Efectivo contado',
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            if (difference != null) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final (label, color) = differenceLabel(difference);
                  return Text(
                    label,
                    key: const Key('register-difference'),
                    style: AppTypography.labelLg.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              key: const Key('register-close-note'),
              controller: _note,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
            if (_error case final error?)
              Text(
                error,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.statusDue,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('register-close-confirm'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : widget.type.label),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.bodySm.copyWith(
      color: strong ? AppColors.onSurface : AppColors.slate600,
      fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

/// Pide el nombre de una caja nueva o el nuevo nombre de una existente.
Future<void> showRegisterNameDialog(
  BuildContext context, {
  required String title,
  required Future<String?> Function(String name) onSave,
  String initial = '',
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _RegisterNameDialog(initial: initial, title: title, onSave: onSave),
);

class _RegisterNameDialog extends StatefulWidget {
  const _RegisterNameDialog({
    required this.initial,
    required this.title,
    required this.onSave,
  });

  final String initial;
  final String title;
  final Future<String?> Function(String name) onSave;

  @override
  State<_RegisterNameDialog> createState() => _RegisterNameDialogState();
}

class _RegisterNameDialogState extends State<_RegisterNameDialog> {
  late final _name = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(_name.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(widget.title),
      content: TextField(
        key: const Key('register-name'),
        controller: _name,
        autofocus: true,
        maxLength: CashRegister.maxName,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Nombre',
          hintText: 'Ej. Caja 2, Barra',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('register-name-save'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

enum _MovementActor { cashier, admin }

/// ¿Quién registra el movimiento? El cajero con su PIN, o el administrador
/// (sin PIN, solo para la recogida de dinero).
class _MovementActorDialog extends StatelessWidget {
  const _MovementActorDialog({required this.title, required this.registerName});

  final String title;
  final String registerName;

  @override
  Widget build(BuildContext context) => SimpleDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: Text('$title · $registerName'),
    children: [
      SimpleDialogOption(
        key: const Key('movement-actor-cashier'),
        onPressed: () => Navigator.of(context).pop(_MovementActor.cashier),
        child: const ListTile(
          leading: Icon(Icons.badge_outlined),
          title: Text('Cajero con su PIN'),
          subtitle: Text('Ingreso o retiro, a nombre del cajero del turno'),
        ),
      ),
      SimpleDialogOption(
        key: const Key('movement-actor-admin'),
        onPressed: () => Navigator.of(context).pop(_MovementActor.admin),
        child: const ListTile(
          leading: Icon(Icons.admin_panel_settings_outlined),
          title: Text('Administrador'),
          subtitle: Text('Solo la recogida de dinero, sin PIN'),
        ),
      ),
    ],
  );
}
