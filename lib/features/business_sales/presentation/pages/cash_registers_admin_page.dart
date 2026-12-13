import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/business_modules.dart';
import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_add_fab.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/entities/cash_register.dart';
import '../bloc/cash_registers_cubit.dart';
import '../widgets/cash_registers_widgets.dart';
import '../widgets/sales_module_locked.dart';
import 'employees_page.dart';

/// Cajas y cajeros en un solo lugar: qué cajas tiene el negocio, quién las
/// atiende y con qué PIN. Cada caja tiene su pestaña y su cuadre.
class CashRegistersAdminPage extends StatelessWidget {
  const CashRegistersAdminPage({super.key, this.initialTab = 0});

  /// 0 = Cajas, 1 = Cajeros.
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final topBar = AppTopBar(
      title: 'Cajas y cajeros',
      subtitle: 'Qué cajas hay y quién las atiende',
      icon: Icons.point_of_sale_rounded,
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
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab.clamp(0, 1),
      child: Column(
        children: [
          topBar,
          Material(
            color: AppColors.surfaceContainerLowest,
            child: TabBar(
              key: const Key('admin-tabs'),
              labelColor: AppColors.brandTealDeep,
              unselectedLabelColor: AppColors.slate500,
              indicatorColor: AppColors.brandTeal,
              tabs: const [
                Tab(
                  key: Key('admin-tab-registers'),
                  icon: Icon(Icons.point_of_sale_rounded, size: 20),
                  text: 'Cajas',
                ),
                Tab(
                  key: Key('admin-tab-employees'),
                  icon: Icon(Icons.badge_outlined, size: 20),
                  text: 'Cajeros',
                ),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(children: [_RegistersView(), EmployeesView()]),
          ),
        ],
      ),
    );
  }
}

/// Texto corto del estado de una caja.
String _statusText(CashRegister register, CashRegisterCurrent? current) {
  if (!register.isActive) return 'Desactivada';
  return switch (current) {
    CashRegisterCurrent(activeShift: final shift?) =>
      'Abierta · ${shift.employeeName} desde las '
          '${AppFormatters.time(shift.openedAt)}',
    CashRegisterCurrent(waitingForPickup: true) =>
      'Esperando que otro cajero retome el turno',
    _ => 'Cerrada',
  };
}

class _RegistersView extends StatelessWidget {
  const _RegistersView();

  Future<void> _edit(BuildContext context, [CashRegister? register]) async {
    if (!ensureCanWrite(context)) return;
    final cubit = context.read<CashRegistersCubit>();
    await showRegisterNameDialog(
      context,
      title: register == null ? 'Nueva caja' : 'Renombrar caja',
      initial: register?.name ?? '',
      onSave: (name) => cubit.saveRegister((id: register?.id, name: name)),
    );
  }

  Future<void> _toggle(
    BuildContext context,
    CashRegister register,
    bool isActive,
  ) async {
    if (!ensureCanWrite(context)) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<CashRegistersCubit>().setRegisterActive(
      register,
      isActive,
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
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canWrite = WriteAccessScope.canWrite(context);
    return Stack(
      children: [
        BlocBuilder<CashRegistersCubit, CashRegistersState>(
          builder: (context, state) {
            if (state.load == RegistersLoad.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.load == RegistersLoad.failure &&
                state.registers.isEmpty) {
              return Center(
                child: TextButton.icon(
                  onPressed: () => context.read<CashRegistersCubit>().load(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('No pudimos cargar las cajas. Reintentar'),
                ),
              );
            }
            if (state.registers.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Crea tu primera caja y registra a tus cajeros. Cada caja '
                    'tiene su pestaña en Ventas y su propio cuadre; el cajero '
                    'abre su turno con la cédula y el PIN.',
                    key: const Key('admin-registers-empty'),
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                ),
              );
            }
            return ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 96),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Cada caja tiene su pestaña y su propio cuadre. '
                            'Una caja desactivada deja de aparecer, pero su '
                            'historial se conserva. “Este equipo” hace que '
                            'los cobros de este dispositivo vayan siempre a '
                            'esa caja.',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.slate600,
                            ),
                          ),
                        ),
                        for (final register in state.registers) ...[
                          _RegisterTile(
                            register: register,
                            current: state.currents[register.id],
                            isDevice: state.deviceRegisterId == register.id,
                            canWrite: canWrite,
                            onRename: () => _edit(context, register),
                            onToggle: (v) => _toggle(context, register, v),
                            onDevice: () => context
                                .read<CashRegistersCubit>()
                                .assignToDevice(
                                  state.deviceRegisterId == register.id
                                      ? null
                                      : register.id,
                                ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        if (canWrite)
          Positioned(
            right: 16,
            bottom: bottomInset + 16,
            child: AppAddFab(
              key: const Key('admin-register-new'),
              tooltip: 'Nueva caja',
              onPressed: () => _edit(context),
            ),
          ),
      ],
    );
  }
}

class _RegisterTile extends StatelessWidget {
  const _RegisterTile({
    required this.register,
    required this.current,
    required this.isDevice,
    required this.canWrite,
    required this.onRename,
    required this.onToggle,
    required this.onDevice,
  });

  final CashRegister register;
  final CashRegisterCurrent? current;
  final bool isDevice;
  final bool canWrite;
  final VoidCallback onRename;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDevice;

  @override
  Widget build(BuildContext context) {
    final active = register.isActive;
    final inShift = current?.activeShift != null;
    return Container(
      key: Key('admin-register-${register.id}'),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: !active
                  ? AppColors.slate100
                  : inShift
                  ? AppColors.brandTealLight
                  : AppColors.slate100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.point_of_sale_rounded,
              size: 20,
              color: inShift && active
                  ? AppColors.brandTealDeep
                  : AppColors.slate400,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        register.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMd.copyWith(
                          fontWeight: FontWeight.w700,
                          color: active
                              ? AppColors.onSurface
                              : AppColors.slate400,
                        ),
                      ),
                    ),
                    if (isDevice) ...[
                      const SizedBox(width: 8),
                      Container(
                        key: Key('admin-register-device-${register.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandTealLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Este equipo',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.brandTealDeep,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  _statusText(register, current),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          if (active)
            IconButton(
              key: Key('admin-register-use-${register.id}'),
              tooltip: isDevice
                  ? 'Quitar de este equipo'
                  : 'Usar en este equipo',
              onPressed: onDevice,
              icon: Icon(
                isDevice
                    ? Icons.desktop_access_disabled_outlined
                    : Icons.desktop_windows_outlined,
                size: 20,
              ),
            ),
          if (canWrite) ...[
            IconButton(
              key: Key('admin-register-rename-${register.id}'),
              tooltip: 'Renombrar',
              onPressed: onRename,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            Switch(
              key: Key('admin-register-active-${register.id}'),
              value: active,
              onChanged: onToggle,
            ),
          ],
        ],
      ),
    );
  }
}
