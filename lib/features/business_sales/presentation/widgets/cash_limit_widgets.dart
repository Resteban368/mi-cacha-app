import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/write_access.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/cop_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/cash_limit.dart';
import '../bloc/cash_limit_cubit.dart';

/// El tope de efectivo de la pantalla, o `null` si esta no lo tiene (así los
/// widgets de caja siguen funcionando sin él).
CashLimitCubit? maybeCashLimitCubit(BuildContext context) {
  try {
    return context.read<CashLimitCubit>();
  } catch (_) {
    return null;
  }
}

/// Aviso de tope: aparece cuando la caja pasó el porcentaje de aviso o llegó
/// al tope, y desaparece (no ocupa lugar) mientras esté por debajo.
class CashLimitNotice extends StatelessWidget {
  const CashLimitNotice({super.key, required this.cash, this.onPickup});

  /// Efectivo que hay hoy en la caja o turno.
  final num cash;

  /// Abre el formulario de la recogida (retiro). Sin él no hay botón.
  final VoidCallback? onPickup;

  @override
  Widget build(BuildContext context) {
    final cubit = maybeCashLimitCubit(context);
    if (cubit == null) return const SizedBox.shrink();
    return BlocBuilder<CashLimitCubit, CashLimitState>(
      bloc: cubit,
      builder: (context, state) {
        final limit = state.limit;
        final level = limit.levelFor(cash);
        if (!state.loaded || level == CashLimitLevel.ok) {
          return const SizedBox.shrink();
        }
        final reached = level == CashLimitLevel.reached;
        final color = reached ? AppColors.statusDue : AppColors.amber500;
        final canWrite = WriteAccessScope.canWrite(context);
        return Container(
          key: Key(reached ? 'cash-limit-reached' : 'cash-limit-warning'),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color),
          ),
          child: Row(
            children: [
              Icon(
                reached ? Icons.block_rounded : Icons.warning_amber_rounded,
                color: color,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  reached
                      ? 'La caja llegó al tope de ${AppFormatters.cop(limit.limit!)}. '
                            'No se aceptan más cobros en efectivo hasta hacer '
                            'una recogida.'
                      : 'La caja lleva ${AppFormatters.cop(cash.round())} de '
                            '${AppFormatters.cop(limit.limit!)} '
                            '(${limit.percentFor(cash)}%). Haz una recogida '
                            'pronto.',
                  style: AppTypography.bodySm.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onPickup != null && canWrite) ...[
                const SizedBox(width: 10),
                FilledButton(
                  key: const Key('cash-limit-pickup'),
                  onPressed: onPickup,
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: reached ? Colors.white : Colors.black,
                    minimumSize: const Size(0, 40),
                  ),
                  child: const Text('Hacer recogida'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Fija o quita el tope de efectivo del negocio y el % en que se avisa.
Future<void> showCashLimitDialog(BuildContext context) async {
  final cubit = maybeCashLimitCubit(context);
  if (cubit == null || !ensureCanWrite(context)) return;
  final messenger = ScaffoldMessenger.of(context);
  final message = await showDialog<String>(
    context: context,
    builder: (_) => _CashLimitDialog(cubit: cubit),
  );
  if (message == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _CashLimitDialog extends StatefulWidget {
  const _CashLimitDialog({required this.cubit});

  final CashLimitCubit cubit;

  @override
  State<_CashLimitDialog> createState() => _CashLimitDialogState();
}

class _CashLimitDialogState extends State<_CashLimitDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _warn;
  bool _saving = false;
  String? _error;

  CashLimit get _current => widget.cubit.state.limit;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: CopInputFormatter.format(_current.limit ?? 0),
    );
    _warn = TextEditingController(text: '${_current.warnPercent}');
  }

  @override
  void dispose() {
    _amount.dispose();
    _warn.dispose();
    super.dispose();
  }

  Future<void> _save({required bool remove}) async {
    if (_saving) return;
    final amount = CopInputFormatter.parse(_amount.text);
    final warn = int.tryParse(_warn.text.trim()) ?? 0;
    if (!remove && amount == 0) {
      setState(() => _error = 'Escribe el tope, o usa «Quitar tope».');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.cubit.save(
      CashLimit(limit: remove ? null : amount, warnPercent: warn),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(
        remove
            ? 'Tope de caja quitado.'
            : 'Tope fijado en ${AppFormatters.cop(amount)}.',
      );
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
      title: const Text('Tope de efectivo'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cuando el efectivo de una caja llegue al tope, no se aceptan '
              'más cobros en efectivo hasta que hagas una recogida. Los '
              'pagos por otros medios siguen funcionando.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate500),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('cash-limit-amount'),
              controller: _amount,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              inputFormatters: const [CopInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Tope de efectivo',
                prefixText: '\$ ',
                helperText: 'Por caja (o turno). Déjalo así para no tener tope.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cash-limit-warn'),
              controller: _warn,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              decoration: const InputDecoration(
                labelText: 'Avisar al llegar al',
                suffixText: '%',
                helperText: 'Te recordamos hacer la recogida en ese punto.',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const Key('cash-limit-error'),
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.statusDue,
                    fontWeight: FontWeight.w600,
                  ),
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
        if (_current.enabled)
          TextButton(
            key: const Key('cash-limit-remove'),
            onPressed: _saving ? null : () => _save(remove: true),
            child: const Text('Quitar tope'),
          ),
        FilledButton(
          key: const Key('cash-limit-save'),
          onPressed: _saving ? null : () => _save(remove: false),
          child: Text(_saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}
