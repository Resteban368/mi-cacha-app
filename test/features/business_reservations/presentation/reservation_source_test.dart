import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mi_cancha/core/domain/entities/sport.dart';
import 'package:mi_cancha/core/session/write_access.dart';
import 'package:mi_cancha/features/business_reservations/data/datasources/reservations_api_data_source.dart';
import 'package:mi_cancha/features/business_reservations/domain/entities/reservation.dart';
import 'package:mi_cancha/features/business_reservations/domain/usecases/booking_usecases.dart';
import 'package:mi_cancha/features/business_reservations/presentation/bloc/reservation_detail/reservation_detail_cubit.dart';
import 'package:mi_cancha/features/business_reservations/presentation/widgets/reservation_card.dart';
import 'package:mi_cancha/features/business_reservations/presentation/widgets/reservation_detail_sheet.dart';
import 'package:mocktail/mocktail.dart';

class _MockGet extends Mock implements GetReservation {}

class _MockCancel extends Mock implements CancelReservation {}

class _MockStatus extends Mock implements UpdateReservationStatus {}

Map<String, dynamic> _json(Object? source) => {
  'id': 'r1',
  'courtName': 'Cancha 1',
  'sport': 'FUTBOL',
  'start': '2026-12-20T20:00:00.000Z',
  'end': '2026-12-20T21:00:00.000Z',
  'customerName': 'Valderrama',
  'phone': '+57 320 922 0378',
  'totalPrice': 70000,
  'amountPaid': 0,
  'status': 'CONFIRMED',
  'source': ?source,
};

Reservation _reservation(ReservationSource source) => Reservation(
  id: 'r1',
  courtName: 'Cancha 1',
  sport: Sport.futbol,
  start: DateTime.now().add(const Duration(days: 1)),
  end: DateTime.now().add(const Duration(days: 1, hours: 1)),
  customerName: 'Valderrama',
  phone: '+57 320 922 0378',
  totalPrice: 70000,
  amountPaid: 0,
  status: ReservationStatus.confirmed,
  source: source,
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('lectura del origen', () {
    test('la API distingue al jugador del negocio', () {
      expect(
        ReservationsApiDataSource.fromJson(_json('WEB')).source,
        ReservationSource.web,
      );
      expect(
        ReservationsApiDataSource.fromJson(_json('BUSINESS')).source,
        ReservationSource.business,
      );
    });

    test('sin origen o desconocido cuenta como del negocio', () {
      expect(
        ReservationsApiDataSource.fromJson(_json(null)).source,
        ReservationSource.business,
      );
      expect(
        ReservationsApiDataSource.fromJson(_json('OTRO')).source,
        ReservationSource.business,
      );
    });
  });

  group('en pantalla', () {
    Future<void> pumpCard(WidgetTester tester, Reservation r) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReservationCard(
              reservation: r,
              timing: ReservationTiming.upcoming,
            ),
          ),
        ),
      );
    }

    testWidgets('la tarjeta dice quién reservó', (tester) async {
      await pumpCard(tester, _reservation(ReservationSource.web));
      expect(find.textContaining('Reservó: Jugador'), findsOneWidget);

      await pumpCard(tester, _reservation(ReservationSource.business));
      await tester.pump();
      expect(find.textContaining('Reservó: Negocio'), findsOneWidget);
      expect(find.textContaining('Reservó: Jugador'), findsNothing);
    });

    testWidgets('el detalle muestra el origen aunque no tenga etiquetas', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final get = _MockGet();
      when(() => get(any())).thenThrow(Exception());

      Future<void> open(Reservation r) async {
        await tester.pumpWidget(
          WriteAccessScope(
            notifier: WriteAccess()..update(canWrite: true),
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showReservationDetail(
                      context,
                      reservation: r,
                      createCubit: () => ReservationDetailCubit(
                        getReservation: get,
                        cancelReservation: _MockCancel(),
                        updateStatus: _MockStatus(),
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

      await open(_reservation(ReservationSource.web));
      expect(find.byKey(const Key('reservation-source-chip')), findsOneWidget);
      expect(find.text('Reservó: Jugador'), findsOneWidget);
    });
  });
}
