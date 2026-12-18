/// Rutas de la app. Navegar siempre con `context.go` para que solo exista
/// la ruta actual en el stack (sin rutas repetidas).
abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const businessLogin = '/negocio/login';

  /// Entrada del acceso de soporte del panel admin (`?token=...&name=...`).
  static const businessSupport = '/negocio/soporte';

  // Home del administrador de negocio (secciones del menú lateral).
  static const businessReservations = '/negocio/reservas';
  static const businessNewReservation = '/negocio/reservas/nueva';
  static const businessAllReservations = '/negocio/reservas/todas';

  /// Historial de un cliente en el listado de reservas.
  static String businessCustomerReservations(String customerId, String name) =>
      Uri(
        path: businessAllReservations,
        queryParameters: {'cliente': customerId, 'nombre': name},
      ).toString();

  /// Agenda en un día concreto (`?dia=YYYY-MM-DD`).
  static String businessReservationsOn(DateTime day) =>
      '$businessReservations?dia=${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
  static const businessClients = '/negocio/clientes';
  static const businessDashboard = '/negocio/dashboard';
  static const businessPayments = '/negocio/pagos';
  static const businessNewPayment = '/negocio/pagos/nuevo';
  static const businessSales = '/negocio/ventas';
  static const businessProducts = '/negocio/ventas/productos';
  static const businessSuppliers = '/negocio/ventas/proveedores';
  static const businessInventory = '/negocio/inventario';
  static const businessInventoryValuation = '/negocio/inventario/valoracion';
  static const businessInventoryVariation = '/negocio/inventario/variacion';
  static const businessStockCounts = '/negocio/inventario/conteos';
  static const businessStockCount = '/negocio/inventario/conteos/:id';
  static const businessPurchaseOrders = '/negocio/inventario/ordenes';
  static const businessPurchaseOrderNew = '/negocio/inventario/ordenes/nueva';
  static const businessPurchaseOrder = '/negocio/inventario/ordenes/:id';
  static const businessPurchaseOrderEdit =
      '/negocio/inventario/ordenes/:id/editar';
  static const businessEmployees = '/negocio/ventas/cajeros';

  /// Cajas y cajeros en un solo lugar (`?tab=cajeros` abre los cajeros).
  static const businessRegistersAdmin = '/negocio/ventas/cajas';
  static const businessCoupons = '/negocio/cupones';
  static const businessCouponDetail = '/negocio/cupones/:id';
  static String businessCouponDetailPath(String id) => '/negocio/cupones/$id';
  static const businessCourts = '/negocio/canchas';
  static const businessNewCourt = '/negocio/canchas/nueva';
  static const businessEditCourt = '/negocio/canchas/editar/:id';

  static String businessEditCourtFor(String courtId) =>
      '/negocio/canchas/editar/${Uri.encodeComponent(courtId)}';

  /// Formulario de cancha nueva copiando de [courtId] ("Usar como base").
  static String businessNewCourtFrom(String courtId) =>
      '$businessNewCourt?copiar=${Uri.encodeQueryComponent(courtId)}';
  static const businessProfile = '/negocio/mi-negocio';
  static const businessSettings = '/negocio/ajustes';
  static const home = '/home';
}
