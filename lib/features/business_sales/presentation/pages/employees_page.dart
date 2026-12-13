import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/business_modules.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_add_fab.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/entities/employee.dart';
import '../../domain/usecases/employees_usecases.dart';
import '../bloc/employees_cubit.dart';
import '../widgets/sales_module_locked.dart';

/// Cajeros del negocio: quién puede abrir, entregar y cerrar las cajas con
/// su cédula y su PIN. No se borran: se desactivan.
class EmployeesPage extends StatelessWidget {
  const EmployeesPage({super.key});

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

  @override
  Widget build(BuildContext context) {
    final topBar = AppTopBar(
      title: 'Cajeros',
      subtitle: 'Quién abre y cierra las cajas con su PIN',
      icon: Icons.badge_rounded,
      onBack: () => context.canPop()
          ? context.pop()
          : context.go(AppRoutes.businessSales),
    );
    if (!BusinessModulesScope.salesOf(context)) {
      return Column(
        children: [
          topBar,
          const Expanded(child: SalesModuleLocked()),
        ],
      );
    }
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canWrite = WriteAccessScope.canWrite(context);
    return Stack(
      children: [
        Column(
          children: [
            topBar,
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: BlocBuilder<EmployeesCubit, EmployeesState>(
                  builder: (context, state) => switch (state.load) {
                    EmployeesLoad.loading => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    EmployeesLoad.failure => Center(
                      child: TextButton.icon(
                        onPressed: () => context.read<EmployeesCubit>().load(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text(
                          'No pudimos cargar los cajeros. Reintentar',
                        ),
                      ),
                    ),
                    EmployeesLoad.ready when state.employees.isEmpty => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Registra a tus cajeros con su cédula y un PIN de '
                          '4 a 6 dígitos. Con él abren, entregan y cierran '
                          'su caja, y queda registrado quién lo hizo.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.slate600,
                          ),
                        ),
                      ),
                    ),
                    EmployeesLoad.ready => ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        bottomInset + 96,
                      ),
                      itemCount: state.employees.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final employee = state.employees[i];
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _EmployeeTile(
                              employee: employee,
                              onEdit: canWrite
                                  ? () => _edit(context, employee)
                                  : null,
                              onToggle: canWrite
                                  ? (active) =>
                                        _toggle(context, employee, active)
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  },
                ),
              ),
            ),
          ],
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

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.employee, this.onEdit, this.onToggle});

  final Employee employee;
  final VoidCallback? onEdit;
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
                        'CC ${employee.documentId}',
                        if (!active) 'Desactivado',
                      ].join(' · '),
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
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
