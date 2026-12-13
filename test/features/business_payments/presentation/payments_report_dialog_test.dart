import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/core/utils/clock.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payments_report.dart';
import 'package:mi_cancha/features/business_payments/domain/repositories/payments_repository.dart';
import 'package:mi_cancha/features/business_payments/domain/usecases/download_payments_report.dart';
import 'package:mi_cancha/features/business_payments/presentation/bloc/payments_report/payments_report_cubit.dart';
import 'package:mi_cancha/features/business_payments/presentation/widgets/payments_report_dialog.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements PaymentsRepository {}

class _FixedClock extends Clock {
  const _FixedClock();

  @override
  DateTime now() => DateTime(2026, 12, 13, 15, 30);
}

final _file = PaymentsReportFile(
  name: 'pagos-golazo-2026-12-13.pdf',
  bytes: Uint8List.fromList([1, 2, 3]),
  mimeType: 'application/pdf',
);

void main() {
  late _MockRepository repository;
  late List<PaymentsReportFile> shared;

  setUp(() {
    repository = _MockRepository();
    shared = [];
    registerFallbackValue(
      PaymentsReportRequest(
        from: DateTime(2026),
        to: DateTime(2026),
        format: PaymentsReportFormat.pdf,
      ),
    );
  });

  void stubReport([Future<PaymentsReportFile> Function()? answer]) => when(
    () => repository.downloadReport(any()),
  ).thenAnswer((_) => (answer ?? () async => _file)());

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => PaymentsReportCubit(
            downloadReport: DownloadPaymentsReport(repository),
          ),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => BlocProvider.value(
                    value: context.read<PaymentsReportCubit>(),
                    child: PaymentsReportDialog(
                      clock: const _FixedClock(),
                      share: (file) async => shared.add(file),
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  PaymentsReportRequest sent() =>
      verify(() => repository.downloadReport(captureAny())).captured.single
          as PaymentsReportRequest;

  testWidgets('por defecto: hoy, todos los métodos y PDF', (tester) async {
    stubReport();
    await open(tester);

    expect(find.byKey(const Key('payments-report-day')), findsOneWidget);
    await tester.tap(find.byKey(const Key('payments-report-download')));
    await tester.pumpAndSettle();

    final request = sent();
    expect(request.from, DateTime(2026, 12, 13));
    expect(request.to, DateTime(2026, 12, 13));
    expect(request.format, PaymentsReportFormat.pdf);
    expect(request.methodCode, isNull);
    expect(request.customer, isNull);
    expect(shared, [_file]);
    // Al compartir se cierra el diálogo.
    expect(find.text('Informe de pagos'), findsNothing);
  });

  testWidgets('ayer, Excel y cliente', (tester) async {
    stubReport();
    await open(tester);

    await tester.tap(find.byKey(const Key('payments-report-period-yesterday')));
    await tester.tap(find.byKey(const Key('payments-report-format-xlsx')));
    await tester.enterText(
      find.byKey(const Key('payments-report-customer')),
      '  Camilo ',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payments-report-download')));
    await tester.pumpAndSettle();

    final request = sent();
    expect(request.from, DateTime(2026, 12, 12));
    expect(request.to, DateTime(2026, 12, 12));
    expect(request.format, PaymentsReportFormat.xlsx);
    expect(request.customer, 'Camilo');
  });

  testWidgets('filtra por método de pago', (tester) async {
    stubReport();
    await open(tester);

    await tester.tap(find.byKey(const Key('payments-report-method')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nequi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payments-report-download')));
    await tester.pumpAndSettle();

    expect(sent().methodCode, 'NEQUI');
  });

  testWidgets('rango: muestra Desde y Hasta', (tester) async {
    stubReport();
    await open(tester);

    expect(find.byKey(const Key('payments-report-from')), findsNothing);
    await tester.tap(find.byKey(const Key('payments-report-period-range')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('payments-report-from')), findsOneWidget);
    expect(find.byKey(const Key('payments-report-to')), findsOneWidget);
    expect(find.text('Desde 13/12/2026'), findsOneWidget);
  });

  testWidgets('si la API falla muestra el error y deja reintentar', (
    tester,
  ) async {
    stubReport(() => throw const ApiException(ApiErrorKind.server));
    await open(tester);

    await tester.tap(find.byKey(const Key('payments-report-download')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('payments-report-error')), findsOneWidget);
    expect(shared, isEmpty);
    expect(find.text('Informe de pagos'), findsOneWidget);
  });
}
