import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/clock.dart';

import 'package:dio/dio.dart';
import '../location/device_location.dart';
import '../media/photo_picker.dart';
import '../network/api_client.dart';
import '../session/session_manager.dart';
import '../session/business_modules.dart';
import '../session/write_access.dart';
import '../session/session_storage.dart';
import '../catalogs/data/datasources/catalogs_api_data_source.dart';
import '../catalogs/data/datasources/catalogs_data_source.dart';
import '../catalogs/data/repositories/catalogs_repository_impl.dart';
import '../catalogs/domain/repositories/catalogs_repository.dart';
import '../appearance/appearance_cubit.dart';
import '../appearance/appearance_storage.dart';
import '../catalogs/domain/usecases/geography_usecases.dart';
import '../catalogs/domain/usecases/get_catalogs.dart';
import '../../features/business_account/presentation/state/subscription_notice_holder.dart';
import '../../features/business_account/data/datasources/billing_history_api_data_source.dart';
import '../../features/business_account/domain/repositories/billing_history_repository.dart';
import '../../features/business_account/presentation/bloc/billing_history_cubit.dart';
import '../../features/business_account/data/datasources/business_account_api_data_source.dart';
import '../../features/business_account/data/datasources/business_account_data_source.dart';
import '../../features/business_account/data/repositories/business_account_repository_impl.dart';
import '../../features/business_account/domain/repositories/business_account_repository.dart';
import '../../features/business_account/domain/usecases/change_password.dart';
import '../../features/business_account/domain/usecases/get_business_account.dart';
import '../../features/business_account/presentation/bloc/business_account_bloc.dart';
import '../../features/business_account/presentation/bloc/change_password_cubit.dart';
import '../../features/business_clients/data/datasources/business_customers_api_data_source.dart';
import '../../features/business_clients/data/datasources/business_customers_data_source.dart';
import '../../features/business_clients/data/repositories/business_customers_repository_impl.dart';
import '../../features/business_clients/domain/repositories/business_customers_repository.dart';
import '../../features/business_clients/domain/usecases/create_business_customer.dart';
import '../../features/business_clients/domain/usecases/get_business_customers.dart';
import '../../features/business_clients/domain/usecases/update_business_customer.dart';
import '../../features/business_clients/presentation/bloc/business_clients_bloc.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/datasources/business_auth_api_data_source.dart';
import '../../features/auth/domain/usecases/sign_out.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/sign_in.dart';
import '../../features/auth/domain/usecases/sign_in_with_credentials.dart';
import '../../features/auth/presentation/bloc/business_login/business_login_bloc.dart';
import '../../features/auth/presentation/bloc/login_bloc.dart';
import '../../features/business_courts/data/datasources/courts_api_data_source.dart';
import '../../features/business_courts/data/datasources/courts_data_source.dart';
import '../../features/business_courts/data/repositories/courts_repository_impl.dart';
import '../../features/business_courts/domain/repositories/courts_repository.dart';
import '../../features/business_courts/domain/usecases/create_court.dart';
import '../../features/business_courts/domain/usecases/upload_court_photo.dart';
import '../../features/business_courts/domain/usecases/get_courts.dart';
import '../../features/business_courts/domain/usecases/remove_court_photo.dart';
import '../../features/business_courts/domain/usecases/update_court.dart';
import '../../features/business_courts/presentation/bloc/courts_bloc.dart';
import '../../features/business_courts/presentation/bloc/court_form_bloc.dart';
import '../../features/business_payments/data/datasources/payments_api_data_source.dart';
import '../../features/business_payments/data/datasources/payments_data_source.dart';
import '../../features/business_payments/data/repositories/payments_repository_impl.dart';
import '../../features/business_payments/domain/repositories/payments_repository.dart';
import '../../features/business_payments/domain/usecases/create_payment.dart';
import '../../features/business_payments/domain/usecases/download_payments_report.dart';
import '../../features/business_payments/domain/usecases/get_payments.dart';
import '../../features/business_payments/domain/usecases/validate_payment.dart';
import '../../features/business_payments/presentation/bloc/new_payment/new_payment_bloc.dart';
import '../../features/business_payments/presentation/bloc/payments/payments_bloc.dart';
import '../../features/business_payments/presentation/bloc/payments_report/payments_report_cubit.dart';
import '../../features/business_sales/data/datasources/cash_limit_api_data_source.dart';
import '../../features/business_sales/domain/repositories/cash_limit_repository.dart';
import '../../features/business_sales/domain/usecases/cash_limit_usecases.dart';
import '../../features/business_sales/presentation/bloc/cash_limit_cubit.dart';
import '../../features/business_sales/data/datasources/inventory_api_data_source.dart';
import '../../features/business_sales/domain/repositories/inventory_repository.dart';
import '../../features/business_sales/data/datasources/purchase_order_api_data_source.dart';
import '../../features/business_sales/data/datasources/stock_count_api_data_source.dart';
import '../../features/business_sales/domain/repositories/purchase_order_repository.dart';
import '../../features/business_sales/domain/repositories/stock_count_repository.dart';
import '../../features/business_sales/domain/usecases/purchase_order_usecases.dart';
import '../../features/business_sales/domain/usecases/stock_count_usecases.dart';
import '../../features/business_sales/presentation/bloc/purchase_orders_cubit.dart';
import '../../features/business_sales/presentation/bloc/stock_counts_cubit.dart';
import '../../features/business_sales/domain/usecases/inventory_usecases.dart';
import '../../features/business_sales/presentation/bloc/inventory_cubit.dart';
import '../../features/business_sales/data/datasources/cash_api_data_source.dart';
import '../../features/business_sales/data/datasources/sales_api_data_source.dart';
import '../../features/business_sales/data/datasources/sales_data_source.dart';
import '../../features/business_sales/data/repositories/sales_repository_impl.dart';
import '../../features/business_sales/domain/repositories/cash_repository.dart';
import '../../features/business_sales/domain/repositories/sales_repository.dart';
import '../../features/business_sales/domain/usecases/cash_usecases.dart';
import '../../features/business_sales/domain/usecases/sales_usecases.dart';
import '../../features/business_sales/presentation/bloc/cash_cubit.dart';
import '../../features/business_sales/data/datasources/cash_registers_api_data_source.dart';
import '../../features/business_sales/data/datasources/employees_api_data_source.dart';
import '../../features/business_sales/domain/repositories/cash_registers_repository.dart';
import '../../features/business_sales/domain/repositories/employees_repository.dart';
import '../../features/business_sales/domain/usecases/cash_registers_usecases.dart';
import '../../features/business_sales/domain/usecases/employees_usecases.dart';
import '../../features/business_sales/presentation/bloc/cash_registers_cubit.dart';
import '../../features/business_sales/presentation/bloc/employees_cubit.dart';
import '../../features/business_sales/presentation/bloc/inventory_reports_cubit.dart';
import '../session/active_cash_register.dart';
import '../session/device_cash_register.dart';
import '../session/shift_identities.dart';
import '../../features/business_sales/presentation/bloc/products_cubit.dart';
import '../../features/business_coupons/data/datasources/coupons_api_data_source.dart';
import '../../features/business_coupons/domain/repositories/coupon_repository.dart';
import '../../features/business_coupons/domain/usecases/coupon_usecases.dart';
import '../../features/business_coupons/presentation/bloc/coupon_detail_cubit.dart';
import '../../features/business_coupons/presentation/bloc/coupons_cubit.dart';
import '../../features/business_sales/presentation/bloc/suppliers_cubit.dart';
import '../../features/business_sales/presentation/bloc/sale_cart_cubit.dart';
import '../../features/business_sales/presentation/bloc/sales_cubit.dart';
import '../../features/business_setup/domain/usecases/get_setup_progress.dart';
import '../../features/business_setup/presentation/business_setup_gate.dart';
import '../../features/business_profile/data/datasources/business_api_data_source.dart';
import '../../features/business_profile/data/datasources/business_data_source.dart';
import '../../features/business_profile/data/repositories/business_repository_impl.dart';
import '../../features/business_profile/domain/repositories/business_repository.dart';
import '../../features/business_profile/domain/usecases/get_my_business.dart';
import '../../features/business_profile/domain/usecases/business_photo_usecases.dart';
import '../../features/business_profile/domain/usecases/get_online_booking_link.dart';
import '../../features/business_profile/domain/usecases/save_business.dart';
import '../../features/business_profile/presentation/bloc/business_city_cubit.dart';
import '../../features/business_profile/presentation/bloc/business_profile_bloc.dart';
import '../../features/business_reservations/data/datasources/reservations_api_data_source.dart';
import '../../features/business_reservations/data/datasources/reservations_data_source.dart';
import '../../features/business_reservations/data/repositories/reservations_repository_impl.dart';
import '../../features/business_reservations/domain/repositories/reservations_repository.dart';
import '../../features/business_reservations/domain/usecases/get_day_reservations.dart';
import '../../features/business_reservations/domain/usecases/booking_usecases.dart';
import '../../features/business_reservations/presentation/bloc/business_reservations_bloc.dart';
import '../../features/business_reservations/presentation/bloc/new_reservation/new_reservation_bloc.dart';
import '../../features/business_reservations/presentation/bloc/reservation_detail/reservation_detail_cubit.dart';
import '../../features/business_reservations/presentation/bloc/reservations_list/reservations_list_bloc.dart';
import '../../features/splash/data/datasources/app_info_data_source.dart';
import '../../features/splash/data/repositories/app_info_repository_impl.dart';
import '../../features/splash/data/repositories/session_repository_impl.dart';
import '../../features/splash/domain/repositories/app_info_repository.dart';
import '../../features/splash/domain/repositories/session_repository.dart';
import '../../features/business_dashboard/data/datasources/business_dashboard_api_data_source.dart';
import '../../features/business_dashboard/data/repositories/business_dashboard_repository_impl.dart';
import '../../features/business_dashboard/domain/repositories/business_dashboard_repository.dart';
import '../../features/business_dashboard/domain/usecases/get_business_dashboard.dart';
import '../../features/business_dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/business_notifications/data/datasources/browser_push.dart';
import '../../features/business_notifications/data/datasources/inbox_api_data_source.dart';
import '../../features/business_notifications/data/repositories/notifications_inbox_repository_impl.dart';
import '../../features/business_notifications/domain/repositories/notifications_inbox_repository.dart';
import '../../features/business_notifications/domain/usecases/inbox_usecases.dart';
import '../../features/business_notifications/presentation/bloc/notifications_inbox_cubit.dart';
import '../../features/business_notifications/data/datasources/push_api_data_source.dart';
import '../../features/business_notifications/data/repositories/push_repository_impl.dart';
import '../../features/business_notifications/domain/repositories/push_repository.dart';
import '../../features/business_notifications/domain/usecases/push_usecases.dart';
import '../../features/business_notifications/presentation/bloc/business_notifications_cubit.dart';
import '../../features/splash/domain/usecases/get_app_version.dart';
import '../../features/splash/domain/usecases/resolve_start_destination.dart';
import '../../features/splash/presentation/bloc/splash_bloc.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // External
  sl
    ..registerLazySingleton<FlutterSecureStorage>(
      () => const FlutterSecureStorage(),
    )
    ..registerLazySingleton<SharedPreferencesAsync>(SharedPreferencesAsync.new)
    ..registerLazySingleton(() => AppearanceStorage(sl()))
    ..registerLazySingleton(() => AppearanceCubit(sl()))
    ..registerLazySingleton<Clock>(Clock.new)
    // Sesión y API
    ..registerLazySingleton<SessionStorage>(() => SecureSessionStorage(sl()))
    ..registerLazySingleton(() => SessionManager(sl()))
    ..registerLazySingleton(() => ActiveCashRegister(sl()))
    ..registerLazySingleton(() => ShiftIdentities(sl()))
    ..registerLazySingleton(() => DeviceCashRegister(sl()))
    ..registerLazySingleton(WriteAccess.new)
    ..registerLazySingleton(BusinessModules.new)
    ..registerLazySingleton<Dio>(() => buildApiClient(sl(), sl()));

  _initCatalogs();
  _initSplash();
  _initAuth();
  _initBusinessReservations();
  _initBusinessPayments();
  _initBusinessSales();
  _initBusinessProfile();
  _initBusinessAccount();
  _initBusinessNotifications();
  _initBusinessCourts();
  _initBusinessClients();
  _initBusinessDashboard();
  _initBusinessSetup();
}

void _initCatalogs() {
  sl
    ..registerLazySingleton<CatalogsDataSource>(
      () => CatalogsApiDataSource(sl()),
    )
    ..registerLazySingleton<CatalogsRepository>(
      () => CatalogsRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetCatalogs(sl()))
    ..registerLazySingleton(() => GetDepartments(sl()))
    ..registerLazySingleton(() => GetCities(sl()));
}

void _initSplash() {
  sl
    // Data sources
    ..registerLazySingleton<AppInfoDataSource>(AppInfoDataSourceImpl.new)
    // Repositories
    ..registerLazySingleton<SessionRepository>(
      () => SessionRepositoryImpl(sl(), sl()),
    )
    ..registerLazySingleton<AppInfoRepository>(
      () => AppInfoRepositoryImpl(sl()),
    )
    // Use cases
    ..registerLazySingleton(() => ResolveStartDestination(sl()))
    ..registerLazySingleton(() => GetAppVersion(sl()))
    // Bloc: factory, una instancia nueva por pantalla
    ..registerFactory(
      () => SplashBloc(resolveStartDestination: sl(), getAppVersion: sl()),
    );
}

void _initAuth() {
  sl
    ..registerLazySingleton<AuthRemoteDataSource>(FakeAuthRemoteDataSource.new)
    ..registerLazySingleton<BusinessAuthApiDataSource>(
      () => BusinessAuthApiDataSourceImpl(sl()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        playerDataSource: sl(),
        businessApi: sl(),
        session: sl(),
        beforeSignOut: _disablePushQuietly,
      ),
    )
    ..registerLazySingleton(() => SignIn(sl()))
    ..registerLazySingleton(() => SignInWithCredentials(sl()))
    ..registerLazySingleton(() => SignOut(sl()))
    ..registerFactory(() => LoginBloc(signIn: sl()))
    ..registerFactory(() => BusinessLoginBloc(signInWithCredentials: sl()));
}

void _initBusinessReservations() {
  sl
    ..registerLazySingleton<ReservationsDataSource>(
      () => ReservationsApiDataSource(sl()),
    )
    ..registerLazySingleton<ReservationsRepository>(
      () => ReservationsRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetDayReservations(sl()))
    ..registerLazySingleton(() => GetSportAvailability(sl()))
    ..registerLazySingleton(() => SearchCustomers(sl()))
    ..registerLazySingleton(() => CreateReservation(sl()))
    ..registerLazySingleton(() => GetReservation(sl()))
    ..registerLazySingleton(() => CancelReservation(sl()))
    ..registerLazySingleton(() => UpdateReservationStatus(sl()))
    ..registerLazySingleton(() => ListReservations(sl()))
    ..registerFactory(
      () => ReservationsListBloc(listReservations: sl(), getCourts: sl()),
    )
    ..registerFactory(
      () => BusinessReservationsBloc(
        getDayReservations: sl(),
        getCourts: sl(),
        clock: sl(),
      ),
    )
    ..registerFactory(
      () => ReservationDetailCubit(
        getReservation: sl(),
        cancelReservation: sl(),
        updateStatus: sl(),
        voidSale: sl(),
      ),
    )
    ..registerFactory(
      () => NewReservationBloc(
        getCourts: sl(),
        getCatalogs: sl(),
        getSportAvailability: sl(),
        searchCustomers: sl(),
        createReservation: sl(),
        clock: sl(),
      ),
    );
}

void _initBusinessSales() {
  sl
    ..registerLazySingleton<CouponRepository>(() => CouponsApiDataSource(sl()))
    ..registerLazySingleton(() => GetCoupons(sl()))
    ..registerLazySingleton(() => GetCoupon(sl()))
    ..registerLazySingleton(() => SaveCoupon(sl()))
    ..registerLazySingleton(() => SetCouponActive(sl()))
    ..registerLazySingleton(() => SetCouponImage(sl()))
    ..registerLazySingleton(() => RemoveCouponImage(sl()))
    ..registerLazySingleton(() => DeleteCoupon(sl()))
    ..registerLazySingleton(() => GetCouponCards(sl()))
    ..registerLazySingleton(() => GetCustomerCoupons(sl()))
    ..registerLazySingleton(() => RedeemCoupon(sl()))
    ..registerFactory(
      () => CouponsCubit(
        getCoupons: sl(),
        saveCoupon: sl(),
        setCouponActive: sl(),
        setCouponImage: sl(),
        removeCouponImage: sl(),
        deleteCoupon: sl(),
      ),
    )
    ..registerFactory(() => CouponDetailCubit(getCoupon: sl(), getCards: sl()))
    ..registerLazySingleton<SalesDataSource>(
      () => SalesApiDataSource(sl(), sl<ActiveCashRegister>()),
    )
    ..registerLazySingleton<SalesRepository>(() => SalesRepositoryImpl(sl()))
    ..registerLazySingleton(() => GetProducts(sl()))
    ..registerLazySingleton(() => SaveProduct(sl()))
    ..registerLazySingleton(() => SetProductActive(sl()))
    ..registerLazySingleton(() => GetSales(sl()))
    ..registerLazySingleton(() => CreateSale(sl()))
    ..registerLazySingleton(() => VoidSale(sl()))
    ..registerFactory(
      () => SaleCartCubit(
        getProducts: sl(),
        createSale: sl(),
        getDayReservations: sl(),
      ),
    )
    ..registerFactory(() => SalesCubit(getSales: sl(), voidSale: sl()))
    ..registerLazySingleton<CashRepository>(() => CashApiDataSource(sl()))
    ..registerLazySingleton<CashLimitRepository>(
      () => CashLimitApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetCashLimit(sl()))
    ..registerLazySingleton(() => SaveCashLimit(sl()))
    ..registerFactory(() => CashLimitCubit(getLimit: sl(), saveLimit: sl()))
    ..registerLazySingleton(() => GetCashStatus(sl()))
    ..registerLazySingleton(() => OpenCash(sl()))
    ..registerLazySingleton(() => CloseCash(sl()))
    ..registerLazySingleton(() => CutCash(sl()))
    ..registerLazySingleton(() => GetCashHistory(sl()))
    ..registerLazySingleton(() => DownloadCashReport(sl()))
    ..registerLazySingleton(() => AddCashExpense(sl()))
    ..registerLazySingleton(() => VoidCashExpense(sl()))
    ..registerLazySingleton(() => AddCashMovement(sl()))
    ..registerLazySingleton(() => VoidCashMovement(sl()))
    ..registerLazySingleton(() => GetSuppliers(sl()))
    ..registerLazySingleton(() => SaveSupplier(sl()))
    ..registerLazySingleton(() => SetSupplierActive(sl()))
    ..registerLazySingleton<InventoryRepository>(
      () => InventoryApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetInventory(sl()))
    ..registerLazySingleton(() => AddStockEntry(sl()))
    ..registerLazySingleton(() => AdjustStock(sl()))
    ..registerLazySingleton(() => ConfigureStock(sl()))
    ..registerLazySingleton(() => GetStockMovements(sl()))
    ..registerLazySingleton(() => GetInventoryValuation(sl()))
    ..registerLazySingleton(() => GetInventoryVariation(sl()))
    ..registerLazySingleton(() => DownloadInventoryReport(sl()))
    ..registerFactory(() => InventoryReportCubit(downloadReport: sl()))
    ..registerLazySingleton(() => DownloadImportTemplate(sl()))
    ..registerLazySingleton(() => PreviewInventoryImport(sl()))
    ..registerLazySingleton(() => CommitInventoryImport(sl()))
    ..registerFactory(
      () => InventoryImportCubit(
        downloadTemplate: sl(),
        preview: sl(),
        commit: sl(),
      ),
    )
    ..registerFactory(() => InventoryValuationCubit(getValuation: sl()))
    ..registerFactory(() => InventoryVariationCubit(getVariation: sl()))
    ..registerLazySingleton<StockCountRepository>(
      () => StockCountApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetStockCounts(sl()))
    ..registerLazySingleton(() => GetStockCount(sl()))
    ..registerLazySingleton(() => StartStockCount(sl()))
    ..registerLazySingleton(() => SaveStockCount(sl()))
    ..registerLazySingleton(() => ApproveStockCount(sl()))
    ..registerLazySingleton(() => CancelStockCount(sl()))
    ..registerFactory(() => StockCountsCubit(getCounts: sl(), startCount: sl()))
    ..registerFactory(
      () => StockCountCubit(
        getCount: sl(),
        saveCount: sl(),
        approveCount: sl(),
        cancelCount: sl(),
      ),
    )
    ..registerLazySingleton<PurchaseOrderRepository>(
      () => PurchaseOrderApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetPurchaseOrders(sl()))
    ..registerLazySingleton(() => GetPurchaseOrder(sl()))
    ..registerLazySingleton(() => GetPurchaseSuggestions(sl()))
    ..registerLazySingleton(() => SavePurchaseOrder(sl()))
    ..registerLazySingleton(() => ReceivePurchaseOrder(sl()))
    ..registerLazySingleton(() => CancelPurchaseOrder(sl()))
    ..registerFactory(
      () => PurchaseOrdersCubit(getOrders: sl(), getSuggestions: sl()),
    )
    ..registerFactory(
      () => PurchaseOrderCubit(
        getOrder: sl(),
        receiveOrder: sl(),
        cancelOrder: sl(),
      ),
    )
    ..registerFactory(
      () => PurchaseOrderFormCubit(
        getInventory: sl(),
        getSuppliers: sl(),
        getOrder: sl(),
        getSuggestions: sl(),
        saveOrder: sl(),
      ),
    )
    ..registerLazySingleton<EmployeesRepository>(
      () => EmployeesApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetEmployees(sl()))
    ..registerLazySingleton(() => SaveEmployee(sl()))
    ..registerLazySingleton(() => SetEmployeeActive(sl()))
    ..registerFactory(
      () => EmployeesCubit(
        getEmployees: sl(),
        saveEmployee: sl(),
        setEmployeeActive: sl(),
      ),
    )
    ..registerLazySingleton<CashRegistersRepository>(
      () => CashRegistersApiDataSource(sl()),
    )
    ..registerLazySingleton(() => GetCashRegisters(sl()))
    ..registerLazySingleton(() => GetCashRegisterCurrent(sl()))
    ..registerLazySingleton(() => SaveCashRegister(sl()))
    ..registerLazySingleton(() => SetCashRegisterActive(sl()))
    ..registerLazySingleton(() => OpenCashShift(sl()))
    ..registerLazySingleton(() => CloseCashShift(sl()))
    ..registerLazySingleton(() => GetCashRegisterHistory(sl()))
    ..registerLazySingleton(() => AddShiftExpense(sl()))
    ..registerLazySingleton(() => VoidShiftExpense(sl()))
    ..registerLazySingleton(() => AddShiftMovement(sl()))
    ..registerLazySingleton(() => VoidShiftMovement(sl()))
    ..registerFactory(
      () => CashRegistersCubit(
        getRegisters: sl(),
        getCurrent: sl(),
        saveRegister: sl(),
        setRegisterActive: sl(),
        openShift: sl(),
        closeShift: sl(),
        getHistory: sl(),
        downloadReport: sl(),
        addExpense: sl(),
        voidExpense: sl(),
        addMovement: sl(),
        voidMovement: sl(),
        activeRegister: sl(),
        identities: sl(),
        deviceRegister: sl(),
        getSuppliers: sl(),
        saveSupplier: sl(),
      ),
    )
    ..registerFactory(
      () => InventoryCubit(
        getInventory: sl(),
        addEntry: sl(),
        adjustStock: sl(),
        configureStock: sl(),
        getMovements: sl(),
        getSuppliers: sl(),
        onAlerts: sl<BusinessModules>().updateStockAlerts,
      ),
    )
    ..registerFactory(
      () => CashCubit(
        getStatus: sl(),
        openCash: sl(),
        closeCash: sl(),
        cutCash: sl(),
        getHistory: sl(),
        downloadReport: sl(),
        addExpense: sl(),
        voidExpense: sl(),
        getSuppliers: sl(),
        saveSupplier: sl(),
        addMovement: sl(),
        voidMovement: sl(),
      ),
    )
    ..registerFactory(
      () => SuppliersCubit(
        getSuppliers: sl(),
        saveSupplier: sl(),
        setSupplierActive: sl(),
      ),
    )
    ..registerFactory(
      () => ProductsCubit(
        getProducts: sl(),
        saveProduct: sl(),
        setProductActive: sl(),
        getCatalogs: sl(),
      ),
    );
}

void _initBusinessPayments() {
  sl
    ..registerLazySingleton<PaymentsDataSource>(
      () => PaymentsApiDataSource(sl(), sl<ActiveCashRegister>()),
    )
    ..registerLazySingleton<PaymentsRepository>(
      () => PaymentsRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetPayments(sl()))
    ..registerLazySingleton(() => ValidatePayment(sl()))
    ..registerLazySingleton(() => CreatePayment(sl()))
    ..registerLazySingleton(() => DownloadPaymentsReport(sl()))
    ..registerFactory(() => PaymentsReportCubit(downloadReport: sl()))
    ..registerFactory(
      () => PaymentsBloc(getPayments: sl(), validatePayment: sl()),
    )
    ..registerFactory(
      () => NewPaymentBloc(
        createPayment: sl(),
        getBusinessCustomers: sl(),
        listReservations: sl(),
        getCustomerCoupons: sl(),
        getReservation: sl(),
      ),
    );
}

void _initBusinessProfile() {
  sl
    ..registerLazySingleton<BusinessDataSource>(
      () => BusinessApiDataSource(sl()),
    )
    ..registerLazySingleton<BusinessRepository>(
      () => BusinessRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetMyBusiness(sl()))
    ..registerLazySingleton(() => SaveBusiness(sl()))
    ..registerLazySingleton(() => AddBusinessPhoto(sl()))
    ..registerLazySingleton(() => RemoveBusinessPhoto(sl()))
    ..registerLazySingleton(() => ReorderBusinessPhotos(sl()))
    ..registerLazySingleton(() => GetOnlineBookingLink(sl()))
    ..registerLazySingleton<PhotoPicker>(ImagePickerPhotoPicker.new)
    ..registerLazySingleton<DeviceLocation>(GeolocatorDeviceLocation.new)
    ..registerFactory(
      () => BusinessProfileBloc(
        getMyBusiness: sl(),
        saveBusiness: sl(),
        addPhoto: sl(),
        removePhoto: sl(),
        reorderPhotos: sl(),
        getBookingLink: sl(),
        getCatalogs: sl(),
      ),
    )
    ..registerFactory(
      () => BusinessCityCubit(getDepartments: sl(), getCities: sl()),
    );
}

/// Quita el aviso push del navegador antes de cerrar sesión (endpoint
/// público: funciona aunque el token haya vencido). Si falla (sin
/// red, por ejemplo) se ignora: cerrar sesión no puede quedar bloqueado.
Future<void> _disablePushQuietly() async {
  try {
    await sl<PushRepository>().forget().timeout(const Duration(seconds: 5));
  } catch (_) {}
}

void _initBusinessNotifications() {
  sl
    ..registerLazySingleton<PushApiDataSource>(() => PushApiDataSource(sl()))
    ..registerLazySingleton<BrowserPush>(createBrowserPush)
    ..registerLazySingleton<PushRepository>(
      () => PushRepositoryImpl(api: sl(), browser: sl()),
    )
    ..registerLazySingleton(() => GetPushStatus(sl()))
    ..registerLazySingleton(() => EnablePush(sl()))
    ..registerLazySingleton(() => DisablePush(sl()))
    ..registerLazySingleton(() => InboxApiDataSource(sl()))
    ..registerLazySingleton<NotificationsInboxRepository>(
      () => NotificationsInboxRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetNotifications(sl()))
    ..registerLazySingleton(() => GetUnreadNotificationsCount(sl()))
    ..registerLazySingleton(() => MarkNotificationRead(sl()))
    ..registerLazySingleton(() => MarkAllNotificationsRead(sl()))
    ..registerFactory(
      () => NotificationsInboxCubit(
        getNotifications: sl(),
        getUnreadCount: sl(),
        markRead: sl(),
        markAllRead: sl(),
        clock: sl(),
      ),
    )
    ..registerFactory(
      () => BusinessNotificationsCubit(
        getStatus: sl(),
        enable: sl(),
        disable: sl(),
      ),
    );
}

void _initBusinessAccount() {
  sl
    ..registerLazySingleton<BusinessAccountDataSource>(
      () => BusinessAccountApiDataSource(sl()),
    )
    ..registerLazySingleton<BusinessAccountRepository>(
      () => BusinessAccountRepositoryImpl(sl()),
    )
    ..registerLazySingleton(SubscriptionNoticeHolder.new)
    ..registerLazySingleton(() => GetBusinessAccount(sl()))
    ..registerLazySingleton(() => ChangePassword(sl()))
    ..registerFactory(
      () => BusinessAccountBloc(
        getAccount: sl(),
        getMyBusiness: sl(),
        getAppVersion: sl(),
      ),
    )
    ..registerFactory(() => ChangePasswordCubit(changePassword: sl()))
    ..registerLazySingleton<BillingHistoryRepository>(
      () => BillingHistoryApiDataSource(sl()),
    )
    ..registerFactory(() => BillingHistoryCubit(sl()));
}

void _initBusinessCourts() {
  sl
    ..registerLazySingleton<CourtsDataSource>(() => CourtsApiDataSource(sl()))
    ..registerLazySingleton<CourtsRepository>(() => CourtsRepositoryImpl(sl()))
    ..registerLazySingleton(() => CreateCourt(sl()))
    ..registerLazySingleton(() => UploadCourtPhoto(sl()))
    ..registerLazySingleton(() => GetCourts(sl()))
    ..registerLazySingleton(() => UpdateCourt(sl()))
    ..registerLazySingleton(() => RemoveCourtPhoto(sl()))
    ..registerFactory(
      () => CourtFormBloc(
        getMyBusiness: sl(),
        getAccount: sl(),
        getCourts: sl(),
        getCatalogs: sl(),
        createCourt: sl(),
        updateCourt: sl(),
        uploadPhoto: sl(),
        removePhoto: sl(),
      ),
    )
    ..registerFactory(() => CourtsBloc(getCourts: sl()));
}

void _initBusinessClients() {
  sl
    ..registerLazySingleton<BusinessCustomersDataSource>(
      () => BusinessCustomersApiDataSource(sl()),
    )
    ..registerLazySingleton<BusinessCustomersRepository>(
      () => BusinessCustomersRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetBusinessCustomers(sl()))
    ..registerLazySingleton(() => CreateBusinessCustomer(sl()))
    ..registerLazySingleton(() => UpdateBusinessCustomer(sl()))
    ..registerFactory(
      () => BusinessClientsBloc(
        getBusinessCustomers: sl(),
        createBusinessCustomer: sl(),
        updateBusinessCustomer: sl(),
      ),
    );
}

void _initBusinessDashboard() {
  sl
    ..registerLazySingleton<BusinessDashboardDataSource>(
      () => BusinessDashboardApiDataSource(sl()),
    )
    ..registerLazySingleton<BusinessDashboardRepository>(
      () => BusinessDashboardRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => GetBusinessDashboard(sl()))
    ..registerFactory(() => DashboardBloc(getDashboard: sl(), getCourts: sl()));
}

void _initBusinessSetup() {
  sl
    ..registerLazySingleton(() => GetSetupProgress(sl(), sl()))
    ..registerLazySingleton(() => BusinessSetupGate(sl(), sl()));
}
