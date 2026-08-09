import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/client/home_screen.dart';
import '../screens/client/request_service_screen.dart';
import '../screens/client/request_detail_screen.dart';
import '../screens/client/my_vehicles_screen.dart';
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
      final isAuthRoute = state.matchedLocation == '/login' || state.matchedLocation == '/register';

      if (!isAuthenticated && !isAuthRoute) {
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