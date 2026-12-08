import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/application/auth_route_guard.dart';
import '../../features/auth/presentation/screens/change_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/password_change_required_screen.dart';
import '../../features/auth/presentation/screens/password_recovery_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/clientes/domain/entities/cliente.dart';
import '../../features/clientes/presentation/cliente_routes.dart';
import '../../features/clientes/presentation/screens/cliente_form_screen.dart';
import '../../features/forum/presentation/forum_routes.dart';
import '../../features/forum/presentation/forum_screens.dart';
import '../../features/invoices/presentation/invoice_routes.dart';
import '../../features/invoices/domain/entities/issued_invoice.dart';
import '../../features/invoices/presentation/screens/invoice_detail_screen.dart';
import '../../features/invoices/presentation/screens/invoice_form_screen.dart';
import '../../features/invoices/presentation/screens/invoice_issued_screen.dart';
import '../../features/invoices/presentation/screens/invoice_map_screen.dart';
import '../../features/invoices/presentation/screens/invoice_pdf_screen.dart';
import '../../features/invoices/presentation/screens/invoice_verify_screen.dart';
import '../../features/news/domain/news.dart';
import '../../features/news/presentation/news_routes.dart';
import '../../features/news/presentation/news_screens.dart';
import '../../features/products/domain/entities/product.dart';
import '../../features/products/presentation/product_routes.dart';
import '../../features/products/presentation/screens/product_form_screen.dart';
import '../../features/videos/presentation/screens/video_player_screen.dart';
import '../../features/videos/presentation/screens/videos_screen.dart';
import '../../features/videos/presentation/video_routes.dart';
import '../../shared/navigation/main_shell.dart';
import '../../features/company/presentation/company_routes.dart';
import '../../features/company/presentation/company_screen.dart';
import '../../features/rates/presentation/rates_routes.dart';
import '../../features/rates/presentation/rates_screen.dart';

/// Router de la aplicación.
///
/// `AuthRouteGuard` decide el acceso según la sesión: restauración al
/// arrancar, rutas protegidas, cambio obligatorio de contraseña y regreso al
/// login tras logout, expiración o HTTP 401. `AuthRouterRefresh` vuelve a
/// evaluar la redirección cada vez que cambia la sesión.
final appRouterProvider = Provider<GoRouter>((ref) {
  const guard = AuthRouteGuard(
    splash: AuthRoutes.splash,
    login: AuthRoutes.login,
    changePassword: AuthRoutes.changePassword,
    home: AuthRoutes.home,
    publicRoutes: {
      AuthRoutes.login,
      AuthRoutes.register,
      AuthRoutes.recoverPassword,
    },
  );

  final router = GoRouter(
    initialLocation: AuthRoutes.splash,
    refreshListenable: ref.read(authRouterRefreshProvider),
    redirect: (context, state) => guard.redirect(
      authState: ref.read(authControllerProvider),
      restoring: ref.read(authRestoringProvider),
      location: state.uri.toString(),
    ),
    routes: [
      GoRoute(
        path: AuthRoutes.splash,
        name: 'inicio',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AuthRoutes.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AuthRoutes.register,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AuthRoutes.recoverPassword,
        name: 'recuperar-clave',
        builder: (context, state) => PasswordRecoveryScreen(
          initialEmail: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: AuthRoutes.changePassword,
        name: 'cambiar-clave',
        builder: (context, state) => const PasswordChangeRequiredScreen(),
      ),
      GoRoute(
        path: AuthRoutes.accountPassword,
        name: 'cuenta-cambiar-clave',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: AuthRoutes.home,
        name: 'home',
        builder: (context, state) => const MainShell(),
      ),
      // COM-002: catálogo y reproducción de videos (rutas protegidas).
      GoRoute(
        path: VideoRoutes.catalog,
        name: 'videos',
        builder: (context, state) => const VideosScreen(),
        routes: [
          GoRoute(
            path: ':${VideoRoutes.videoIdParam}',
            name: 'video',
            builder: (context, state) => VideoPlayerScreen(
              videoId: state.pathParameters[VideoRoutes.videoIdParam]!,
            ),
          ),
        ],
      ),
      // CLI-001: alta y edición de clientes (rutas protegidas). La lista vive
      // en la pestaña Clientes de MainShell.
      GoRoute(
        path: ClienteRoutes.nuevo,
        name: 'cliente-nuevo',
        builder: (context, state) => const ClienteFormScreen(),
      ),
      GoRoute(
        path: ClienteRoutes.editarPattern,
        name: 'cliente-editar',
        builder: (context, state) =>
            ClienteFormScreen(cliente: state.extra as Cliente?),
      ),
      // FAC-001: formulario de factura con la ubicación de FAC-002 (ruta
      // protegida).
      GoRoute(
        path: InvoiceRoutes.newInvoice,
        name: 'nueva-factura',
        builder: (context, state) => const InvoiceFormScreen(),
      ),
      // FAC-003: resultado de la emisión y estado DGII (ruta protegida).
      GoRoute(
        path: InvoiceRoutes.issued,
        name: 'factura-emitida',
        builder: (context, state) =>
            InvoiceIssuedScreen(invoice: state.extra as IssuedInvoice?),
      ),
      // HIS-002/003: detalle, PDF, mapa y verificación de facturas.
      GoRoute(
        path: InvoiceRoutes.map,
        name: 'facturas-mapa',
        builder: (context, state) =>
            InvoiceMapScreen(focusId: state.extra as String?),
      ),
      GoRoute(
        path: InvoiceRoutes.verify,
        name: 'facturas-verificar',
        builder: (context, state) => const InvoiceVerifyScreen(),
      ),
      GoRoute(
        path: InvoiceRoutes.detailPattern,
        name: 'factura-detalle',
        builder: (context, state) => InvoiceDetailScreen(
          invoiceId: state.pathParameters[InvoiceRoutes.idParam]!,
        ),
      ),
      GoRoute(
        path: InvoiceRoutes.pdfPattern,
        name: 'factura-pdf',
        builder: (context, state) => InvoicePdfScreen(
          invoiceId: state.pathParameters[InvoiceRoutes.idParam]!,
        ),
      ),
      // PRO-001: alta y edición de productos. La lista vive en MainShell.
      GoRoute(
        path: ProductRoutes.create,
        name: 'producto-nuevo',
        builder: (context, state) => const ProductFormScreen(),
      ),
      GoRoute(
        path: ProductRoutes.editPattern,
        name: 'producto-editar',
        builder: (context, state) =>
            ProductFormScreen(product: state.extra as Product?),
      ),
      // COM-001: noticias.
      GoRoute(
        path: NewsRoutes.list,
        name: 'noticias',
        builder: (context, state) => const NewsListScreen(),
        routes: [
          GoRoute(
            path: ':${NewsRoutes.idParam}',
            name: 'noticia',
            builder: (context, state) => NewsDetailScreen(
              newsId:
                  int.tryParse(state.pathParameters[NewsRoutes.idParam]!) ?? -1,
              preview: state.extra is NewsItem ? state.extra as NewsItem : null,
            ),
          ),
        ],
      ),
      // COM-003: foro.
      GoRoute(
        path: ForumRoutes.list,
        name: 'foro',
        builder: (context, state) => const ForumListScreen(),
      ),
      GoRoute(
        path: ForumRoutes.ask,
        name: 'foro-preguntar',
        builder: (context, state) => const ForumAskScreen(),
      ),
      GoRoute(
        path: ForumRoutes.detailPattern,
        name: 'foro-pregunta',
        builder: (context, state) => ForumQuestionScreen(
          questionId: state.pathParameters[ForumRoutes.idParam]!,
        ),
      ),
      // EXT-001: Mi empresa (datos y logo de los PDF) y tasas de cambio.
      GoRoute(
        path: CompanyRoutes.company,
        name: 'mi-empresa',
        builder: (context, state) => const CompanyScreen(),
      ),
      GoRoute(
        path: RatesRoutes.rates,
        name: 'tasas',
        builder: (context, state) => const RatesScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);

  return router;
});
