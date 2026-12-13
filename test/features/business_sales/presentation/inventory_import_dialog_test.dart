import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/network/api_exception.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory_import.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/inventory_report.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/inventory_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/inventory_usecases.dart';
import 'package:mi_cancha/features/business_sales/presentation/bloc/inventory_reports_cubit.dart';
import 'package:mi_cancha/features/business_sales/presentation/widgets/inventory_import_dialog.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements InventoryRepository {}

final _excel = InventoryImportFile(
  name: 'productos.xlsx',
  bytes: Uint8List.fromList([1, 2, 3]),
);

const _item = ImportItem(
  row: 2,
  code: 'HIE-5',
  name: 'Hielo',
  unit: 'kg',
  price: 3000,
  cost: 1800,
  quantity: 12.5,
);

const _good = InventoryImportPreview(
  totalRows: 1,
  items: [_item],
  errors: [],
  errorCount: 0,
  withStock: 1,
  totalCost: 22500,
);

const _bad = InventoryImportPreview(
  totalRows: 2,
  items: [_item],
  errors: [
    ImportIssue(
      row: 3,
      column: 'Nombre',
      message: 'Ya tienes un producto llamado "Agua".',
    ),
  ],
  errorCount: 1,
  withStock: 1,
  totalCost: 22500,
);

void main() {
  late _MockRepository repository;
  late InventoryImportFile? picked;
  late List<InventoryReportFile> shared;

  setUpAll(() => registerFallbackValue(_excel));

  setUp(() {
    repository = _MockRepository();
    picked = _excel;
    shared = [];
  });

  InventoryImportCubit buildCubit() => InventoryImportCubit(
    downloadTemplate: DownloadImportTemplate(repository),
    preview: PreviewInventoryImport(repository),
    commit: CommitInventoryImport(repository),
  );

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => buildCubit(),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => BlocProvider.value(
                    value: context.read<InventoryImportCubit>(),
                    child: InventoryImportDialog(
                      pick: () async => picked,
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

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('archivo válido: muestra lo que crea y confirma', (tester) async {
    when(() => repository.previewImport(any())).thenAnswer((_) async => _good);
    when(() => repository.commitImport(any())).thenAnswer(
      (_) async =>
          const InventoryImportResult(created: 1, entries: 1, totalCost: 22500),
    );
    await open(tester);

    await tapKey(tester, 'import-choose');
    expect(find.byKey(const Key('import-ok')), findsOneWidget);
    expect(find.text('HIE-5'), findsOneWidget);
    expect(find.text('Hielo'), findsOneWidget);
    expect(find.text('Otro'), findsOneWidget);
    expect(find.text('12,5'), findsOneWidget);
    expect(find.text('1–1 de 1'), findsOneWidget);
    expect(find.byKey(const Key('import-next')), findsNothing);
    expect(find.text('Cargar 1 producto'), findsOneWidget);
    verifyNever(() => repository.commitImport(any()));

    await tapKey(tester, 'import-confirm');
    expect(find.byKey(const Key('import-done')), findsOneWidget);
    expect(find.text('Se creó 1 producto.'), findsOneWidget);
    verify(() => repository.commitImport(_excel)).called(1);
  });

  testWidgets('con errores los lista y no deja cargar', (tester) async {
    when(() => repository.previewImport(any())).thenAnswer((_) async => _bad);
    await open(tester);

    await tapKey(tester, 'import-choose');
    expect(find.byKey(const Key('import-errors')), findsOneWidget);
    expect(find.text('Nombre'), findsOneWidget);
    expect(find.textContaining('Ya tienes un producto'), findsOneWidget);
    expect(find.byKey(const Key('import-confirm')), findsNothing);
    verifyNever(() => repository.commitImport(any()));
  });

  testWidgets('elegir otro archivo vuelve a revisar', (tester) async {
    var calls = 0;
    when(
      () => repository.previewImport(any()),
    ).thenAnswer((_) async => ++calls == 1 ? _bad : _good);
    await open(tester);

    await tapKey(tester, 'import-choose');
    expect(find.byKey(const Key('import-errors')), findsOneWidget);
    await tapKey(tester, 'import-other-file');
    expect(find.byKey(const Key('import-ok')), findsOneWidget);
  });

  testWidgets('si se cancela el selector no pasa nada', (tester) async {
    picked = null;
    await open(tester);

    await tapKey(tester, 'import-choose');
    verifyNever(() => repository.previewImport(any()));
    expect(find.byKey(const Key('import-choose')), findsOneWidget);
  });

  testWidgets('descarga la plantilla y la comparte', (tester) async {
    final template = InventoryReportFile(
      name: 'plantilla-inventario-mi-cancha.xlsx',
      bytes: Uint8List.fromList([1]),
      mimeType: InventoryReportFormat.xlsx.mimeType,
    );
    when(() => repository.importTemplate()).thenAnswer((_) async => template);
    await open(tester);

    await tapKey(tester, 'import-template');
    expect(shared, [template]);
  });

  testWidgets('si la API falla al revisar, lo dice y deja reintentar', (
    tester,
  ) async {
    when(
      () => repository.previewImport(any()),
    ).thenThrow(const ApiException(ApiErrorKind.server));
    await open(tester);

    await tapKey(tester, 'import-choose');
    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.byKey(const Key('import-choose')), findsOneWidget);
  });

  testWidgets('si falla al confirmar, conserva la revisión para reintentar', (
    tester,
  ) async {
    when(() => repository.previewImport(any())).thenAnswer((_) async => _good);
    when(
      () => repository.commitImport(any()),
    ).thenThrow(const ApiException(ApiErrorKind.server));
    await open(tester);

    await tapKey(tester, 'import-choose');
    await tapKey(tester, 'import-confirm');
    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.byKey(const Key('import-confirm')), findsOneWidget);
  });

  testWidgets('con muchos productos los pagina de 10 en 10', (tester) async {
    final many = InventoryImportPreview(
      totalRows: 23,
      items: [
        for (var i = 1; i <= 23; i++)
          ImportItem(
            row: i + 1,
            code: 'P-${i.toString().padLeft(4, '0')}',
            name: 'Producto $i',
            unit: 'und',
            price: 1000,
          ),
      ],
      errors: const [],
      errorCount: 0,
      withStock: 0,
      totalCost: 0,
    );
    when(() => repository.previewImport(any())).thenAnswer((_) async => many);
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    await tapKey(tester, 'import-choose');

    expect(find.text('1–10 de 23'), findsOneWidget);
    expect(find.text('Producto 10'), findsOneWidget);
    expect(find.text('Producto 11'), findsNothing);
    expect(find.text('Página 1 de 3'), findsOneWidget);

    await tapKey(tester, 'import-next');
    await tapKey(tester, 'import-next');
    expect(find.text('21–23 de 23'), findsOneWidget);
    expect(find.text('Producto 23'), findsOneWidget);
    expect(find.text('Producto 20'), findsNothing);
    expect(
      tester.widget<IconButton>(find.byKey(const Key('import-next'))).onPressed,
      isNull,
    );

    await tapKey(tester, 'import-prev');
    expect(find.text('11–20 de 23'), findsOneWidget);
    expect(find.text('Cargar 23 productos'), findsOneWidget);
  });
}
