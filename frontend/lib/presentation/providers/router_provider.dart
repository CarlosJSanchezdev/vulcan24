import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/legal_content.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/legal/legal_page_screen.dart';
import '../widgets/legal_links.dart';
import '../screens/client/home_screen.dart';
import '../screens/client/request_service_screen.dart';
import '../screens/client/request_detail_screen.dart';
import '../screens/client/my_vehicles_screen.dart';
import '../screens/client/emergency_contacts_screen.dart';
import '../screens/client/sos_screen.dart';
import '../screens/client/service_requests_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/technician/technician_available_screen.dart';
import '../screens/technician/technician_my_requests_screen.dart';
import '../screens/client/technician_tracking_screen.dart';
import '../screens/client/payment_screen.dart';
import '../screens/technician/technician_home_screen.dart';
import '../screens/technician/technician_request_detail_screen.dart';
import '../screens/service_center/service_center_home_screen.dart';
import '../screens/admin/admin_home_screen.dart';
import '../screens/admin/admin_services_screen.dart';
import '../screens/admin/admin_tariffs_screen.dart';
import '../screens/admin/admin_users_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      final isAuthenticated = authState.isAuthenticated;
      final location = state.matchedLocation;
      final isAuthRoute = location == '/login' || location == '/register';
      // El paquete legal es público: debe poder abrirse sin sesión.
      final isLegalRoute = location.startsWith('/legal/');

      if (!isAuthenticated && !isAuthRoute && !isLegalRoute) {
        return '/login';
      }
      if (isAuthenticated && isAuthRoute) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      // Paquete legal (público, sin sesión).
      GoRoute(
        path: '/legal/aviso',
        builder: (context, state) =>
            const LegalPageScreen(document: LegalContent.avisoLegal),
      ),
      GoRoute(
        path: '/legal/privacidad',
        builder: (context, state) =>
            const LegalPageScreen(document: LegalContent.privacidad),
      ),
      GoRoute(
        path: '/legal/cookies',
        builder: (context, state) => const LegalPageScreen(
          document: LegalContent.cookies,
          footer: CookiePreferenceButton(),
        ),
      ),
      GoRoute(
        path: '/legal/terminos',
        builder: (context, state) =>
            const LegalPageScreen(document: LegalContent.terminos),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) {
          final user = authState.user;
          if (user == null) return const HomeScreen();
          
          switch (user.role) {
            case 'technician':
              return const TechnicianHomeScreen();
            case 'service_center':
              return const ServiceCenterHomeScreen();
            case 'admin':
              return const AdminHomeScreen();
            default:
              return const HomeScreen();
          }
        },
      ),
      GoRoute(
        path: '/requests',
        builder: (context, state) => const ServiceRequestsScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/technician/available',
        builder: (context, state) => const TechnicianAvailableScreen(),
      ),
      GoRoute(
        path: '/technician/requests',
        builder: (context, state) => const TechnicianMyRequestsScreen(),
      ),
      GoRoute(
        path: '/request-service',
        builder: (context, state) => const RequestServiceScreen(),
      ),
      GoRoute(
        path: '/request/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return RequestDetailScreen(requestId: id);
        },
      ),
      GoRoute(
        path: '/vehicles',
        builder: (context, state) => const MyVehiclesScreen(),
      ),
      GoRoute(
        path: '/emergency-contacts',
        builder: (context, state) => const EmergencyContactsScreen(),
      ),
      GoRoute(
        path: '/sos',
        builder: (context, state) => const SosScreen(),
      ),
      GoRoute(
        path: '/technician/request/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return TechnicianRequestDetailScreen(requestId: id);
        },
      ),
      GoRoute(
        path: '/admin/services',
        builder: (context, state) => const AdminServicesScreen(),
      ),
      GoRoute(
        path: '/admin/tariffs',
        builder: (context, state) => const AdminTariffsScreen(),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (context, state) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: '/track/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return TechnicianTrackingScreen(requestId: id);
        },
      ),
      GoRoute(
        path: '/payment/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return PaymentScreen(requestId: id);
        },
      ),
    ],
  );
});