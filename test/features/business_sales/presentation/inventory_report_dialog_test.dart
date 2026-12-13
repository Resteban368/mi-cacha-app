import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory_report.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/inventory_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/inventory_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/inventory_reports_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/widgets/inventory_report_dialog.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements InventoryRepository {}

final _file = InventoryReportFile(
  name: 'saldo-inventario-golazo-2026-12-13.pdf',
  bytes: Uint8List.fromList([1, 2, 3]),
  mimeType: 'application/pdf',
);

void main() {
  late _MockRepository repository;
  late List<InventoryReportFile> shared;

  setUp(() {
    repository = _MockRepository();
    shared = [];
    registerFallbackValue(InventoryReportType.balance);
    registerFallbackValue(InventoryReportFormat.pdf);
  });

  void stubReport([Future<InventoryReportFile> Function()? answer]) => when(
    () => repository.report(
      type: any(named: 'type'),
      format: any(named: 'format'),
      includeSalePrice: any(named: 'includeSalePrice'),
    ),
  ).thenAnswer((_) => (answer ?? () async => _file)());

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: BlocProvider(
        create: (_) => InventoryReportCubit(
          downloadReport: DownloadInventoryReport(repository),
        ),
        child: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => BlocProvider.value(
                  value: context.read<InventoryReportCubit>(),
                  child: InventoryReportDialog(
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

  Future<void> open(WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('por defecto: saldo en PDF, sin precio de venta', (tester) async {
    stubReport();
    await open(tester);

    expect(find.byKey(const Key('report-sale-price')), findsNothing);
    await tester.tap(find.byKey(const Key('report-download')));
    await tester.pumpAndSettle();

    verify(
      () => repository.report(
        type: InventoryReportType.balance,
        format: InventoryReportFormat.pdf,
        includeSalePrice: false,
      ),
    ).called(1);
    expect(shared, [_file]);
    // Al compartir se cierra el diálogo.
    expect(find.text('Descargar informe'), findsNothing);
  });

  testWidgets('valoración en Excel con precio de venta', (tester) async {
    stubReport();
    await open(tester);

    await tester.tap(find.byKey(const Key('report-type-valuation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-sale-price')));
    await tester.tap(find.byKey(const Key('report-format-xlsx')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-download')));
    await tester.pumpAndSettle();

    verify(
      () => repository.report(
        type: InventoryReportType.valuation,
        format: InventoryReportFormat.xlsx,
        includeSalePrice: true,
      ),
    ).called(1);
  });

  testWidgets('volver a saldo no manda el precio de venta', (tester) async {
    stubReport();
    await open(tester);

    await tester.tap(find.byKey(const Key('report-type-valuation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-sale-price')));
    await tester.tap(find.byKey(const Key('report-type-balance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-download')));
    await tester.pumpAndSettle();

    verify(
      () => repository.report(
        type: InventoryReportType.balance,
        format: InventoryReportFormat.pdf,
        includeSalePrice: false,
      ),
    ).called(1);
  });

  testWidgets('si la API falla muestra el error y deja reintentar', (
    tester,
  ) async {
    stubReport(() => throw const ApiException(ApiErrorKind.server));
    await open(tester);

    await tester.tap(find.byKey(const Key('report-download')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-error')), findsOneWidget);
    expect(shared, isEmpty);
    expect(find.byKey(const Key('report-download')), findsOneWidget);
  });
}
