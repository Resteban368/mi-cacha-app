import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/cop_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/payment_line.dart';
import 'payment_styles.dart';

/// Reparte [total] entre varios métodos de pago (p. ej. efectivo y
/// transferencia). Devuelve las partes cuando suman exactamente el total, o
/// `null` si se cancela.
Future<List<PaymentLine>?> showSplitPaymentDialog(
  BuildContext context, {
  required int total,
  List<PaymentLine> initial = const [],
}) => showDialog<List<PaymentLine>>(
  context: context,
  builder: (_) => SplitPaymentDialog(total: total, initial: initial),
);

class _Row {
  _Row(this.method, int amount, String reference)
    : amount = TextEditingController(text: CopInputFormatter.format(amount)),
      reference = TextEditingController(text: reference);

  PaymentMethod method;
  final TextEditingController amount;
  final TextEditingController reference;

  void dispose() {
    amount.dispose();
    reference.dispose();
  }
}

class SplitPaymentDialog extends StatefulWidget {
  const SplitPaymentDialog({
    super.key,
    required this.total,
    this.initial = const [],
  });

  final int total;
  final List<PaymentLine> initial;

  @override
  State<SplitPaymentDialog> createState() => _SplitPaymentDialogState();
}

class _SplitPaymentDialogState extends State<SplitPaymentDialog> {
  late final List<_Row> _rows;

  @override
  void initState() {
    super.initState();
    _rows = widget.initial.isNotEmpty
        ? [
            for (final line in widget.initial)
              _Row(line.method, line.amount, line.reference ?? ''),
          ]
        : [_Row(PaymentMethod.efectivo, widget.total, '')];
    for (final row in _rows) {
      row.amount.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<PaymentLine> get _lines => [
    for (final row in _rows)
      PaymentLine(
        method: row.method,
        amount: CopInputFormatter.parse(row.amount.text),
        reference: row.method.requiresReference && row.reference.text.isNotEmpty
            ? row.reference.text.trim()
            : null,
      ),
  ];

  int get _remaining => PaymentLine.remaining(widget.total, _lines);

  void _add() {
    final method = PaymentLine.nextMethod(_rows.map((r) => r.method));
    if (method == null) return;
    final left = _remaining;
    final row = _Row(method, left > 0 ? left : 0, '')
      ..amount.addListener(_refresh);
    setState(() => _rows.add(row));
  }

  void _removeAt(int index) {
    final row = _rows.removeAt(index);
    setState(() {});
    // Se libera después de redibujar: el campo aún está en pantalla.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  /// Pone en esta parte lo que falta para completar el total.
  void _fill(_Row row) {
    final current = CopInputFormatter.parse(row.amount.text);
    final value = current + _remaining;
    if (value > 0) row.amount.text = CopInputFormatter.format(value);
  }

  @override
  Widget build(BuildContext context) {
    final lines = _lines;
    final error = PaymentLine.validate(widget.total, lines);
    final left = _remaining;
    final canAdd = left > 0 && _rows.length < PaymentMethod.selectable.length;
    return AlertDialog(
      title: const Text('Dividir el pago'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Total a pagar: ${AppFormatters.cop(widget.total)}',
                style: AppTypography.bodyMd.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final (index, row) in _rows.indexed) ...[
                _LineEditor(
                  key: ObjectKey(row),
                  row: row,
                  usedByOthers: {
                    for (final other in _rows)
                      if (other != row) other.method,
                  },
                  canRemove: _rows.length > 1,
                  canFill: left != 0,
                  onMethod: (method) => setState(() => row.method = method),
                  onFill: () => _fill(row),
                  onRemove: () => _removeAt(index),
                ),
                const SizedBox(height: 10),
              ],
              if (canAdd)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('split-add'),
                    onPressed: _add,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Agregar otro método'),
                  ),
                ),
              const SizedBox(height: 4),
              _Remaining(remaining: left, key: const Key('split-remaining')),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('split-confirm'),
          onPressed: error == null
              ? () => Navigator.of(context).pop(lines)
              : null,
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

class _Remaining extends StatelessWidget {
  const _Remaining({super.key, required this.remaining});

  final int remaining;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (remaining) {
      0 => ('Completo', AppColors.emerald600),
      > 0 => ('Falta ${AppFormatters.cop(remaining)}', AppColors.statusDue),
      _ => ('Se pasa ${AppFormatters.cop(-remaining)}', AppColors.statusDue),
    };
    return Text(
      text,
      textAlign: TextAlign.end,
      style: AppTypography.labelLg.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _LineEditor extends StatelessWidget {
  const _LineEditor({
    super.key,
    required this.row,
    required this.usedByOthers,
    required this.canRemove,
    required this.canFill,
    required this.onMethod,
    required this.onFill,
    required this.onRemove,
  });

  final _Row row;
  final Set<PaymentMethod> usedByOthers;
  final bool canRemove;
  final bool canFill;
  final ValueChanged<PaymentMethod> onMethod;
  final VoidCallback onFill;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: DropdownButtonFormField<PaymentMethod>(
                initialValue: row.method,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Método',
                  isDense: true,
                ),
                items: [
                  for (final method in PaymentMethod.selectable)
                    if (!usedByOthers.contains(method))
                      DropdownMenuItem(
                        value: method,
                        child: Text(method.label),
                      ),
                ],
                onChanged: (method) {
                  if (method != null) onMethod(method);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: TextField(
                controller: row.amount,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  const CopInputFormatter(),
                ],
                decoration: InputDecoration(
                  labelText: 'Valor',
                  prefixText: r'$ ',
                  isDense: true,
                  suffixIcon: canFill
                      ? IconButton(
                          tooltip: 'Completar con lo que falta',
                          icon: const Icon(Icons.auto_fix_high_rounded),
                          iconSize: 18,
                          onPressed: onFill,
                        )
                      : null,
                ),
              ),
            ),
            if (canRemove)
              IconButton(
                tooltip: 'Quitar',
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
          ],
        ),
        if (row.method.requiresReference) ...[
          const SizedBox(height: 8),
          TextField(
            controller: row.reference,
            inputFormatters: [LengthLimitingTextInputFormatter(40)],
            decoration: const InputDecoration(
              labelText: 'Referencia (opcional)',
              isDense: true,
            ),
          ),
        ],
      ],
    );
  }
}
