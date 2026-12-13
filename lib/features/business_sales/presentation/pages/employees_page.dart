import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_add_fab.dart';
import '../../domain/entities/employee.dart';
import '../../domain/usecases/employees_usecases.dart';
import '../bloc/cash_registers_cubit.dart';
import '../bloc/employees_cubit.dart';

/// Lista de cajeros del negocio: quién puede abrir, entregar y cerrar las
/// cajas con su cédula y su PIN. No se borran: se desactivan. Vive dentro de
/// la sección "Cajas y cajeros".
class EmployeesView extends StatelessWidget {
  const EmployeesView({super.key});

  Future<void> _edit(BuildContext context, [Employee? employee]) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<EmployeesCubit>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EmployeeDialog(employee: employee, onSave: cubit.save),
    );
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            employee == null ? 'Cajero registrado.' : 'Cajero actualizado.',
          ),
        ),
      );
  }

  /// Solo el PIN: el cajero olvidó el suyo.
  Future<void> _resetPin(BuildContext context, Employee employee) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<EmployeesCubit>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ResetPinDialog(
        employee: employee,
        onSave: (pin) => cubit.save((
          id: employee.id,
          name: employee.name,
          documentId: employee.documentId,
          pin: pin,
        )),
      ),
    );
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Nuevo PIN guardado para ${employee.name}.')),
      );
  }

  Future<void> _toggle(
    BuildContext context,
    Employee employee,
    bool active,
  ) async {
    if (!ensureCanWrite(context)) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<EmployeesCubit>().setActive(
      employee,
      active,
    );
    if (error == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.statusDue),
      );
  }

  /// Caja en la que cada cajero tiene el turno ahora, por nombre. Vacío si no
  /// hay cajas a mano (p. ej. en pruebas).
  static Map<String, String> _onShift(BuildContext context) {
    try {
      final state = context.watch<CashRegistersCubit>().state;
      return {
        for (final current in state.currents.values)
          if (current.activeShift case final shift?)
            shift.employeeName: current.register.name,
      };
    } on ProviderNotFoundException {
      return const {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canWrite = WriteAccessScope.canWrite(context);
    final onShift = _onShift(context);
    return Stack(
      children: [
        BlocBuilder<EmployeesCubit, EmployeesState>(
          builder: (context, state) => switch (state.load) {
            EmployeesLoad.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            EmployeesLoad.failure => Center(
              child: TextButton.icon(
                onPressed: () => context.read<EmployeesCubit>().load(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('No pudimos cargar los cajeros. Reintentar'),
              ),
            ),
            EmployeesLoad.ready when state.employees.isEmpty => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Registra a tus cajeros con su cédula y un PIN de 4 a 6 '
                  'dígitos. Con él abren, entregan y cierran su caja, y '
                  'queda registrado quién lo hizo.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ),
            ),
            EmployeesLoad.ready => ListView.separated(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 96),
              itemCount: state.employees.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final employee = state.employees[i];
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: _EmployeeTile(
                      employee: employee,
                      registerName: onShift[employee.name],
                      onEdit: canWrite ? () => _edit(context, employee) : null,
                      onResetPin: canWrite
                          ? () => _resetPin(context, employee)
                          : null,
                      onToggle: canWrite
                          ? (active) => _toggle(context, employee, active)
                          : null,
                    ),
                  ),
                );
              },
            ),
          },
        ),
        if (canWrite)
          Positioned(
            right: 16,
            bottom: bottomInset + 16,
            child: AppAddFab(
              tooltip: 'Nuevo cajero',
              onPressed: () => _edit(context),
            ),
          ),
      ],
    );
  }
}

/// `CC ••••567`: la cédula no se muestra completa en la lista.
String maskedDocument(String documentId) {
  if (documentId.length <= 3) return 'CC $documentId';
  return 'CC ••••${documentId.substring(documentId.length - 3)}';
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({
    required this.employee,
    this.registerName,
    this.onEdit,
    this.onResetPin,
    this.onToggle,
  });

  final Employee employee;

  /// Caja en la que tiene el turno ahora, si lo tiene.
  final String? registerName;
  final VoidCallback? onEdit;
  final VoidCallback? onResetPin;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final active = employee.isActive;
    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: active ? AppColors.brandTealLight : AppColors.slate100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.badge_outlined,
                  size: 20,
                  color: active ? AppColors.brandTealDeep : AppColors.slate400,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.name,
                      style: AppTypography.bodyMd.copyWith(
                        fontWeight: FontWeight.w700,
                        color: active
                            ? AppColors.onSurface
                            : AppColors.slate400,
                      ),
                    ),
                    Text(
                      [
                        maskedDocument(employee.documentId),
                        if (registerName != null) 'En turno: $registerName',
                        if (!active) 'Desactivado',
                      ].join(' · '),
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              if (onResetPin != null)
                IconButton(
                  key: Key('employee-reset-pin-${employee.id}'),
                  tooltip: 'Restablecer PIN',
                  onPressed: onResetPin,
                  icon: const Icon(Icons.password_rounded, size: 20),
                ),
              Tooltip(
                message: active ? 'Desactivar' : 'Activar',
                child: Switch(
                  key: Key('employee-active-${employee.id}'),
                  value: active,
                  onChanged: onToggle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cajero nuevo o editado. La cédula no se cambia; el PIN, solo si se
/// escribe uno nuevo.
class _EmployeeDialog extends StatefulWidget {
  const _EmployeeDialog({required this.onSave, this.employee});

  final Employee? employee;
  final Future<String?> Function(EmployeeDraft draft) onSave;

  @override
  State<_EmployeeDialog> createState() => _EmployeeDialogState();
}

class _EmployeeDialogState extends State<_EmployeeDialog> {
  late final _name = TextEditingController(text: widget.employee?.name);
  late final _document = TextEditingController(
    text: widget.employee?.documentId,
  );
  final _pin = TextEditingController();
  bool _saving = false;
  String? _error;

  bool get _editing => widget.employee != null;

  @override
  void dispose() {
    _name.dispose();
    _document.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave((
      id: widget.employee?.id,
      name: _name.text,
      documentId: _document.text,
      pin: _pin.text,
    ));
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
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      title: Text(_editing ? 'Editar cajero' : 'Nuevo cajero'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('employee-name'),
              controller: _name,
              autofocus: !_editing,
              maxLength: Employee.maxName,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('employee-document'),
              controller: _document,
              enabled: !_editing,
              keyboardType: TextInputType.number,
              inputFormatters: [
                ...digits,
                LengthLimitingTextInputFormatter(15),
              ],
              decoration: InputDecoration(
                labelText: 'Cédula',
                helperText: _editing
                    ? 'La cédula no se puede cambiar.'
                    : 'Solo números, sin puntos.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('employee-pin'),
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [...digits, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(
                labelText: _editing ? 'PIN nuevo (opcional)' : 'PIN',
                helperText: _editing
                    ? 'Déjalo vacío para conservar el actual.'
                    : 'De 4 a 6 dígitos. Dáselo solo al cajero.',
              ),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 10),
              Text(
                error,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.statusDue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('employee-save'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

/// Solo cambia el PIN de un cajero.
class _ResetPinDialog extends StatefulWidget {
  const _ResetPinDialog({required this.employee, required this.onSave});

  final Employee employee;
  final Future<String?> Function(String pin) onSave;

  @override
  State<_ResetPinDialog> createState() => _ResetPinDialogState();
}

class _ResetPinDialogState extends State<_ResetPinDialog> {
  final _pin = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!Employee.pinPattern.hasMatch(_pin.text)) {
      setState(() => _error = 'El PIN tiene entre 4 y 6 dígitos.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(_pin.text);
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
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: Text('Nuevo PIN · ${widget.employee.name}'),
    content: TextField(
      key: const Key('employee-new-pin'),
      controller: _pin,
      autofocus: true,
      obscureText: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'PIN nuevo',
        helperText: 'De 4 a 6 dígitos. El anterior deja de servir.',
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('employee-new-pin-save'),
        onPressed: _saving ? null : _submit,
        child: Text(_saving ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}
