import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/usecases/sign_out.dart';
import '../../features/auth/presentation/bloc/business_login/business_login_bloc.dart';
import '../../features/auth/presentation/bloc/login_bloc.dart';
import '../../features/auth/presentation/pages/support_access_page.dart';
import '../../features/auth/presentation/pages/business_login_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/business_account/domain/usecases/get_business_account.dart';
import '../../features/business_notifications/domain/repositories/push_repository.dart';
import '../../features/business_notifications/presentation/bloc/business_notifications_cubit.dart';
import '../../features/business_notifications/presentation/bloc/notifications_inbox_cubit.dart';
import '../../features/business_notifications/presentation/widgets/notifications_inbox_host.dart';
import '../../features/business_account/presentation/bloc/billing_history_cubit.dart';
import '../../features/business_account/presentation/bloc/business_account_bloc.dart';
import '../../features/business_account/presentation/bloc/change_password_cubit.dart';
import '../../features/business_account/presentation/pages/business_account_page.dart';
import '../../features/business_account/presentation/widgets/subscription_notice_widgets.dart';
import '../../features/business_account/presentation/state/subscription_notice_holder.dart';
import '../../features/business_account/domain/entities/subscription_notice.dart';
import '../../features/business_clients/presentation/bloc/business_clients_bloc.dart';
import '../../features/business_clients/presentation/bloc/business_clients_event.dart';
import '../../features/business_clients/presentation/pages/business_clients_page.dart';
import '../../features/business_reservations/domain/entities/customer.dart';
import '../../features/business_courts/presentation/bloc/courts_bloc.dart';
import '../../features/business_courts/presentation/bloc/court_form_bloc.dart';
import '../../features/business_courts/presentation/pages/business_courts_page.dart';
import '../../features/business_courts/presentation/pages/court_form_page.dart';
import '../../features/business_home/presentation/pages/business_home_shell.dart';
import '../../features/business_dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/business_dashboard/presentation/pages/business_dashboard_page.dart';
import '../../features/business_home/presentation/widgets/read_only_banner.dart';
import '../../features/business_payments/presentation/bloc/new_payment/new_payment_bloc.dart';
import '../../features/business_payments/presentation/bloc/payments/payments_bloc.dart';
import '../../features/business_payments/presentation/pages/new_payment_page.dart';
import '../../features/business_payments/presentation/pages/payments_page.dart';
import '../../features/business_sales/presentation/bloc/cash_limit_cubit.dart';
import '../../features/business_sales/presentation/bloc/cash_cubit.dart';
import '../../features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import '../../features/business_sales/presentation/bloc/employees_cubit.dart';
import '../../features/business_sales/presentation/bloc/inventory_reports_cubit.dart';
import '../../features/business_sales/presentation/pages/cash_registers_admin_page.dart';
import '../../features/business_sales/presentation/bloc/purchase_orders_cubit.dart';
import '../../features/business_sales/presentation/bloc/stock_counts_cubit.dart';
import '../../features/business_sales/presentation/pages/purchase_order_form_page.dart';
import '../../features/business_sales/presentation/pages/purchase_order_page.dart';
import '../../features/business_sales/presentation/pages/purchase_orders_page.dart';
import '../../features/business_sales/presentation/pages/stock_count_page.dart';
import '../../features/business_sales/presentation/pages/stock_counts_page.dart';
import '../../features/business_sales/presentation/pages/inventory_valuation_page.dart';
import '../../features/business_sales/presentation/pages/inventory_variation_page.dart';
import '../../features/business_sales/presentation/bloc/products_cubit.dart';
import '../../features/business_coupons/presentation/bloc/coupon_detail_cubit.dart';
import '../../features/business_coupons/presentation/bloc/coupons_cubit.dart';
import '../../features/business_coupons/presentation/pages/coupon_detail_page.dart';
import '../../features/business_coupons/presentation/pages/coupons_page.dart';
import '../../features/business_sales/presentation/bloc/suppliers_cubit.dart';
import '../../features/business_sales/domain/usecases/inventory_usecases.dart';
import '../../features/business_sales/presentation/bloc/inventory_cubit.dart';
import '../../features/business_sales/presentation/pages/inventory_page.dart';
import '../../features/business_sales/presentation/pages/suppliers_page.dart';
import '../../features/business_sales/presentation/bloc/sales_cubit.dart';
import '../../features/business_sales/presentation/pages/products_page.dart';
import '../../features/business_sales/presentation/pages/sales_page.dart';
import '../../features/business_profile/presentation/bloc/business_city_cubit.dart';
import '../../features/business_profile/presentation/bloc/business_profile_bloc.dart';
import '../../features/business_profile/presentation/pages/business_profile_page.dart';
import '../../features/business_reservations/presentation/bloc/business_reservations_bloc.dart';
import '../../features/business_reservations/presentation/bloc/new_reservation/new_reservation_bloc.dart';
import '../../features/business_reservations/domain/entities/reservation_query.dart';
import '../../features/business_reservations/presentation/bloc/reservation_detail/reservation_detail_cubit.dart';
import '../../features/business_reservations/presentation/bloc/reservations_list/reservations_list_bloc.dart';
import '../../features/business_reservations/presentation/pages/business_reservations_list_page.dart';
import '../../features/business_reservations/presentation/pages/business_new_reservation_page.dart';
import '../../features/business_reservations/presentation/pages/business_reservations_page.dart';
import '../../features/business_setup/domain/entities/setup_progress.dart';
import '../../features/business_setup/presentation/business_setup_gate.dart';
import '../../features/placeholder/placeholder_page.dart';
import '../../features/splash/presentation/bloc/splash_bloc.dart';
import '../../features/splash/presentation/pages/splash_page.dart';
import '../config/feature_flags.dart';
import '../di/injection_container.dart';
import '../location/device_location.dart';
import '../media/photo_picker.dart';
import '../session/business_modules.dart';
import '../session/session_manager.dart';
import '../session/write_access.dart';
import '../../features/business_profile/domain/usecases/get_my_business.dart';
import '../usecase/usecase.dart';
import 'app_routes.dart';

GoRouter buildAppRouter(SessionManager session) {
  // Navegador raíz: permite abrir pantallas a pantalla completa por encima
  // del menú lateral (p. ej. "Nuevo pago").
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  return _buildRouter(rootNavigatorKey, session);
}

/// Protege el panel del negocio: sin sesión de administrador (o cuando la
/// API respondió 401) se vuelve al login de negocio; con sesión, el login
/// lleva directo al panel.
///
/// Con [setup], mientras falte la configuración inicial solo se abre la
/// pantalla del paso pendiente (primero Mi negocio, después Canchas).
Future<String?> businessGuard(
  SessionManager session,
  String path, {
  BusinessSetupGate? setup,
}) async {
  final isBusinessArea = path.startsWith('/negocio/');
  if (!isBusinessArea) return null;
  // El acceso de soporte abre su propia sesión: no exige haber ingresado antes.
  if (path == AppRoutes.businessSupport) return null;
  await session.restore();
  final isLogin = path == AppRoutes.businessLogin;
  if (!session.isBusinessAdmin) {
    return isLogin ? null : AppRoutes.businessLogin;
  }
  // Sin dato (sin conexión) no se bloquea nada.
  final step = (await setup?.load())?.step ?? SetupStep.done;
  final target = setup?.consumePendingTarget();
  if (target != null && target != path) return target;
  if (isLogin) return step.path;
  return step.allows(path) ? null : step.path;
}

/// Mientras el acceso de jugadores esté oculto, sus pantallas llevan al
/// login de negocio (incluye el splash).
String? playerAccessRedirect(
  String path, {
  bool enabled = FeatureFlags.playerAccess,
}) {
  if (enabled) return null;
  final isPlayerRoute = path == AppRoutes.login || path == AppRoutes.home;
  return isPlayerRoute ? AppRoutes.businessLogin : null;
}

Future<void> _signOut() => sl<SignOut>()(const NoParams());

/// `?dia=2026-10-15` → día local; `null` si falta o no es válido.
DateTime? _dayParam(String? value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value ?? '');
  if (match == null) return null;
  return DateTime(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}

/// Solo lectura si no hay suscripción o no está activa.
/// Carga la cuenta: si se puede escribir y, de paso, los módulos activos.
/// Día en que se mostró por última vez el diálogo de cobro de la suscripción.
const _noticeShownKey = 'subscription_notice_shown_on';

Future<bool> _loadCanWrite() async {
  final account = await sl<GetBusinessAccount>()(const NoParams());
  final modules = sl<BusinessModules>()
    ..update(sales: account.salesModule.enabled);
  if (modules.sales) {
    // Contador del menú Inventario; si falla, se queda como estaba.
    sl<GetInventory>()(
      const NoParams(),
    ).then((inventory) => modules.updateStockAlerts(inventory.alerts)).ignore();
  }
  final subscription = account.subscription;
  String? businessName;
  try {
    businessName = (await sl<GetMyBusiness>()(const NoParams()))?.name;
  } catch (_) {
    // El nombre solo adorna el mensaje de WhatsApp.
  }
  sl<SubscriptionNoticeHolder>().update(
    notice: subscription == null ? null : SubscriptionNotice.from(subscription),
    businessName: businessName,
  );
  return subscription?.isActive ?? false;
}

GoRouter _buildRouter(
  GlobalKey<NavigatorState> rootNavigatorKey,
  SessionManager session,
) => GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.splash,
  // Re-evalúa la guarda cuando la sesión cambia (login, logout, 401) o la
  // configuración inicial avanza.
  refreshListenable: Listenable.merge([session, sl<BusinessSetupGate>()]),
  redirect: (_, state) async =>
      playerAccessRedirect(state.uri.path) ??
      await businessGuard(
        session,
        state.uri.path,
        setup: sl<BusinessSetupGate>(),
      ),
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      builder: (_, _) => BlocProvider(
        create: (_) => sl<SplashBloc>()..add(const SplashStarted()),
        child: const SplashPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (_, _) => BlocProvider(
        create: (_) => sl<LoginBloc>(),
        child: const LoginPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.businessSupport,
      builder: (_, state) => SupportAccessPage(
        session: session,
        token: state.uri.queryParameters['token'],
        name: state.uri.queryParameters['name'],
      ),
    ),
    GoRoute(
      path: AppRoutes.businessLogin,
      builder: (_, _) => BlocProvider(
        create: (_) => sl<BusinessLoginBloc>(),
        child: BusinessLoginPage(sessionExpired: session.consumeExpired()),
      ),
    ),
    // Home de negocio: ShellRoute (no stateful) para que solo la sección
    // visible esté montada; se cambia de sección con `go` (menú lateral).
    ShellRoute(
      builder: (_, state, child) => BusinessModulesScope(
        notifier: sl<BusinessModules>(),
        child: WriteAccessRefresher(
          writeAccess: sl<WriteAccess>(),
          loadCanWrite: _loadCanWrite,
          child: SubscriptionNoticeHost(
            holder: sl<SubscriptionNoticeHolder>(),
            readLastShown: () =>
                sl<SharedPreferencesAsync>().getString(_noticeShownKey),
            writeLastShown: (day) =>
                sl<SharedPreferencesAsync>().setString(_noticeShownKey, day),
            child: NotificationsInboxHost(
              createCubit: () => sl<NotificationsInboxCubit>(),
              createPushCubit: () => sl<BusinessNotificationsCubit>(),
              notificationsChanged: sl<PushRepository>().notificationsChanged,
              child: BusinessHomeShell(
                location: state.uri.path,
                onSignOut: _signOut,
                setup: sl<BusinessSetupGate>(),
                child: child,
              ),
            ),
          ),
        ),
      ),
      routes: [
        GoRoute(
          path: AppRoutes.businessReservations,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<BusinessReservationsBloc>()
                ..add(
                  ReservationsRequested(
                    _dayParam(state.uri.queryParameters['dia']),
                  ),
                ),
              child: BusinessReservationsPage(
                createDetailCubit: () => sl<ReservationDetailCubit>(),
                newReservations: sl<PushRepository>().newReservations,
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessAllReservations,
          pageBuilder: (_, state) {
            final customerId = state.uri.queryParameters['cliente'];
            return NoTransitionPage(
              key: ValueKey(state.uri.toString()),
              child: BlocProvider(
                create: (_) => sl<ReservationsListBloc>()
                  ..add(
                    ReservationsListStarted(
                      ReservationQuery(customerId: customerId),
                    ),
                  ),
                child: BusinessReservationsListPage(
                  createDetailCubit: () => sl<ReservationDetailCubit>(),
                  customerName: state.uri.queryParameters['nombre'],
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.businessNewReservation,
          pageBuilder: (_, state) {
            final customer = state.extra is Customer
                ? state.extra as Customer
                : null;
            return NoTransitionPage(
              // La URL completa: "Nueva reserva" desde el resumen (con otro
              // `?refresh=`) empieza con el formulario limpio.
              key: ValueKey(state.uri.toString()),
              child: BlocProvider(
                create: (_) => sl<NewReservationBloc>()
                  ..add(
                    NewReservationStarted(
                      courtId: state.uri.queryParameters['cancha'],
                      day: _dayParam(state.uri.queryParameters['dia']),
                      customer: customer,
                    ),
                  ),
                child: const BusinessNewReservationPage(),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.businessClients,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) =>
                  sl<BusinessClientsBloc>()
                    ..add(const BusinessClientsStarted()),
              child: const BusinessClientsPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessDashboard,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<DashboardBloc>()..add(const DashboardStarted()),
              child: const BusinessDashboardPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessPayments,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<PaymentsBloc>()..add(const PaymentsRequested()),
              child: const PaymentsPage(),
            ),
          ),
          routes: [
            GoRoute(
              path: 'nuevo',
              parentNavigatorKey: rootNavigatorKey,
              builder: (_, state) => BlocProvider(
                create: (_) => sl<NewPaymentBloc>(),
                child: NewPaymentPage.fromExtra(state.extra),
              ),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.businessSales,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => sl<SalesCubit>()..load()),
                BlocProvider(create: (_) => sl<CashCubit>()..load()),
                BlocProvider(create: (_) => sl<CashRegistersCubit>()..load()),
                BlocProvider(create: (_) => sl<CashLimitCubit>()..load()),
              ],
              child: const SalesPage(),
            ),
          ),
        ),
        // Hermana (no hija) de Ventas: solo una de las dos queda montada.
        GoRoute(
          path: AppRoutes.businessProducts,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<ProductsCubit>()..load(),
              child: const ProductsPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessInventory,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<InventoryCubit>()..load(),
              child: const InventoryPage(),
            ),
          ),
        ),
        // Hermanas (no hijas) de Inventario y Ventas, como Proveedores.
        GoRoute(
          path: AppRoutes.businessInventoryValuation,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<InventoryValuationCubit>()..load(),
              child: const InventoryValuationPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessInventoryVariation,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<InventoryVariationCubit>()..load(),
              child: const InventoryVariationPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessStockCounts,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<StockCountsCubit>()..load(),
              child: const StockCountsPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessStockCount,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) =>
                  sl<StockCountCubit>()..load(state.pathParameters['id']!),
              child: const StockCountPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessPurchaseOrders,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<PurchaseOrdersCubit>()..load(),
              child: const PurchaseOrdersPage(),
            ),
          ),
        ),
        // "nueva" va antes que ":id" para que no se tome como un id.
        GoRoute(
          path: AppRoutes.businessPurchaseOrderNew,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<PurchaseOrderFormCubit>()
                ..startNew(
                  fromSuggestions:
                      state.uri.queryParameters['sugeridas'] == '1',
                ),
              child: const PurchaseOrderFormPage(
                backTo: AppRoutes.businessPurchaseOrders,
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessPurchaseOrder,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) =>
                  sl<PurchaseOrderCubit>()..load(state.pathParameters['id']!),
              child: const PurchaseOrderPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessPurchaseOrderEdit,
          pageBuilder: (_, state) {
            final id = state.pathParameters['id']!;
            return NoTransitionPage(
              key: state.pageKey,
              child: BlocProvider(
                create: (_) => sl<PurchaseOrderFormCubit>()..startEditing(id),
                child: PurchaseOrderFormPage(
                  backTo: AppRoutes.businessPurchaseOrder.replaceFirst(
                    ':id',
                    id,
                  ),
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.businessRegistersAdmin,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => sl<CashRegistersCubit>()..load()),
                BlocProvider(create: (_) => sl<EmployeesCubit>()..load()),
              ],
              child: CashRegistersAdminPage(
                initialTab: state.uri.queryParameters['tab'] == 'cajeros'
                    ? 1
                    : 0,
              ),
            ),
          ),
        ),
        // Ruta de antes: los cajeros ahora viven en "Cajas y cajeros".
        GoRoute(
          path: AppRoutes.businessEmployees,
          redirect: (_, _) => '${AppRoutes.businessRegistersAdmin}?tab=cajeros',
        ),
        GoRoute(
          path: AppRoutes.businessSuppliers,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<SuppliersCubit>()..load(),
              child: const SuppliersPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessCoupons,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<CouponsCubit>()..load(),
              child: const CouponsPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessCouponDetail,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) =>
                  sl<CouponDetailCubit>()..load(state.pathParameters['id']!),
              child: const CouponDetailPage(),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessCourts,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<CourtsBloc>()..add(const CourtsRequested()),
              child: const BusinessCourtsPage(),
            ),
          ),
        ),
        // Rutas hermanas (no hijas) de la lista: al volver, la lista se crea
        // de nuevo y muestra los cambios.
        GoRoute(
          path: AppRoutes.businessNewCourt,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) => sl<CourtFormBloc>()..add(const CourtFormStarted()),
              child: CourtFormPage(
                photoPicker: sl<PhotoPicker>(),
                copyFromCourtId: state.uri.queryParameters['copiar'],
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessEditCourt,
          pageBuilder: (_, state) {
            final courtId = state.pathParameters['id']!;
            return NoTransitionPage(
              key: state.pageKey,
              child: BlocProvider(
                create: (_) =>
                    sl<CourtFormBloc>()
                      ..add(CourtFormStarted(courtId: courtId)),
                child: CourtFormPage(
                  photoPicker: sl<PhotoPicker>(),
                  courtId: courtId,
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.businessProfile,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      sl<BusinessProfileBloc>()
                        ..add(const BusinessProfileRequested()),
                ),
                BlocProvider(create: (_) => sl<BusinessCityCubit>()),
              ],
              child: BusinessProfilePage(
                photoPicker: sl<PhotoPicker>(),
                deviceLocation: sl<DeviceLocation>(),
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.businessSettings,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: BlocProvider(
              create: (_) =>
                  sl<BusinessAccountBloc>()
                    ..add(const BusinessAccountRequested()),
              child: BusinessAccountPage(
                onSignOut: _signOut,
                createNotificationsCubit: () =>
                    sl<BusinessNotificationsCubit>(),
                createChangePasswordCubit: () => sl<ChangePasswordCubit>(),
                createBillingHistoryCubit: () => sl<BillingHistoryCubit>(),
              ),
            ),
          ),
        ),
      ],
    ),
    // TODO: reemplazar por el home de jugador cuando se implemente.
    GoRoute(
      path: AppRoutes.home,
      builder: (_, _) => const PlaceholderPage(title: 'Inicio'),
    ),
  ],
);
