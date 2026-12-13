import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/core/domain/entities/sport.dart';
import 'package:mi_cancha/features/business_reservations/domain/entities/reservation.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/new_sale.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/product.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/sale.dart';
import 'package:mi_cancha/features/business_sales/domain/repositories/sales_repository.dart';
import 'package:mi_cancha/features/business_sales/domain/usecases/sales_usecases.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements SalesRepository {}

Reservation _reservation({
  int total = 60000,
  int consumptions = 0,
  int paid = 0,
  ReservationGroup? group,
  ReservationStatus status = ReservationStatus.confirmed,
}) => Reservation(
  id: 'r1',
  courtName: 'Cancha 1',
  sport: Sport.futbol,
  start: DateTime(2026, 10, 28, 18),
  end: DateTime(2026, 10, 28, 19),
  customerName: 'Juan',
  phone: '300',
  totalPrice: total,
  consumptionsTotal: consumptions,
  amountPaid: paid,
  status: status,
  group: group,
);

void main() {
  group('Reservation con consumos', () {
    test('el saldo suma cancha y consumos', () {
      final r = _reservation(consumptions: 75000, paid: 60000);
      expect(r.displayTotal, 135000);
      expect(r.displayBalance, 75000);
      expect(r.isFullyPaid, isFalse);
    });

    test('en un grupo usa los consumos de todas las canchas', () {
      final r = _reservation(
        consumptions: 10000,
        group: const ReservationGroup(
          id: 'g1',
          courts: [],
          totalPrice: 120000,
          consumptionsTotal: 30000,
          amountPaid: 120000,
        ),
      );
      expect(r.displayTotal, 150000);
      expect(r.displayConsumptions, 30000);
      expect(r.displayBalance, 30000);
    });

    test('solo confirmadas y jugadas aceptan consumos', () {
      expect(_reservation().acceptsConsumptions, isTrue);
      expect(
        _reservation(status: ReservationStatus.completed).acceptsConsumptions,
        isTrue,
      );
      expect(
        _reservation(status: ReservationStatus.cancelled).acceptsConsumptions,
        isFalse,
      );
      expect(
        _reservation(status: ReservationStatus.noShow).acceptsConsumptions,
        isFalse,
      );
    });
  });

  group('CreateSale', () {
    late _MockRepository repository;

    setUpAll(() => registerFallbackValue(const NewSale(quantities: {})));
    setUp(() => repository = _MockRepository());

    test('pide al menos un producto', () {
      expect(
        () => CreateSale(repository)(
          const NewSale(quantities: {'p1': 0}, reservationId: 'r1'),
        ),
        throwsArgumentError,
      );
      verifyNever(() => repository.createSale(any()));
    });

    test('una venta suelta necesita el método de pago', () {
      expect(
        () => CreateSale(repository)(const NewSale(quantities: {'p1': 2})),
        throwsArgumentError,
      );
    });

    test('limita las unidades por producto', () {
      expect(
        () => CreateSale(repository)(
          const NewSale(quantities: {'p1': 1000}, reservationId: 'r1'),
        ),
        throwsArgumentError,
      );
    });
  });

  test('SaveProduct valida nombre y precio', () {
    final save = SaveProduct(_MockRepository());
    const otro = ProductCategory.otro;
    expect(
      () => save((
        id: null,
        name: ' ',
        category: otro,
        price: 1000,
        code: null,
        unitId: null,
      )),
      throwsArgumentError,
    );
    expect(
      () => save((
        id: null,
        name: 'Agua',
        category: otro,
        price: -1,
        code: null,
        unitId: null,
      )),
      throwsArgumentError,
    );
  });

  test('SaveProduct valida el código y manda la unidad', () async {
    registerFallbackValue(ProductCategory.otro);
    final repository = _MockRepository();
    when(
      () => repository.createProduct(
        name: any(named: 'name'),
        category: any(named: 'category'),
        price: any(named: 'price'),
        code: any(named: 'code'),
        unitId: any(named: 'unitId'),
      ),
    ).thenAnswer((_) async => const Product(id: 'p1', name: 'Hielo', price: 1));
    final save = SaveProduct(repository);
    const otro = ProductCategory.otro;

    expect(
      () => save((
        id: null,
        name: 'Hielo',
        category: otro,
        price: 1,
        code: 'con espacios',
        unitId: null,
      )),
      throwsArgumentError,
    );

    await save((
      id: null,
      name: 'Hielo',
      category: otro,
      price: 1,
      code: ' hie-1 ',
      unitId: 'u-kg',
    ));
    verify(
      () => repository.createProduct(
        name: 'Hielo',
        category: otro,
        price: 1,
        code: 'HIE-1',
        unitId: 'u-kg',
      ),
    ).called(1);

    // Código vacío = que la API lo genere.
    await save((
      id: null,
      name: 'Hielo',
      category: otro,
      price: 1,
      code: '  ',
      unitId: null,
    ));
    verify(
      () => repository.createProduct(
        name: 'Hielo',
        category: otro,
        price: 1,
        code: null,
        unitId: null,
      ),
    ).called(1);
  });

  test('una venta admite cantidades decimales', () async {
    final repository = _MockRepository();
    const sale = NewSale(quantities: {'p1': 0.5}, reservationId: 'r1');
    when(() => repository.createSale(sale)).thenAnswer(
      (_) async => Sale(
        id: 's1',
        total: 0,
        status: SaleStatus.active,
        createdAt: DateTime(2026),
        items: const [],
      ),
    );
    await CreateSale(repository)(sale);
    verify(() => repository.createSale(sale)).called(1);
  });

  test('sugiere la categoría según el nombre', () {
    expect(
      ProductCategory.guess('Gatorade 500 ml'),
      ProductCategory.hidratante,
    );
    expect(ProductCategory.guess('Agua Brisa 600'), ProductCategory.agua);
    expect(ProductCategory.guess('Cerveza Poker'), ProductCategory.cerveza);
    expect(
      ProductCategory.guess('Alquiler de petos'),
      ProductCategory.alquiler,
    );
    expect(ProductCategory.guess('Papas de limón'), ProductCategory.snack);
    expect(ProductCategory.guess('Cinta para muñeca'), ProductCategory.otro);
    expect(ProductCategory.fromApi('RARO'), ProductCategory.otro);
  });
}
