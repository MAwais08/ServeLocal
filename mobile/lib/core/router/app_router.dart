import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/navigation_shells.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/welcome_screen.dart';
import 'package:mobile/features/auth/sign_in_screen.dart';
import 'package:mobile/features/auth/create_account_screen.dart';
import 'package:mobile/features/auth/verify_phone_screen.dart';
import 'package:mobile/features/auth/location_screen.dart';
import 'package:mobile/features/auth/choose_location_screen.dart';
import 'package:mobile/features/auth/forgot_password_screen.dart';
import 'package:mobile/features/auth/reset_password_screen.dart';
import 'package:mobile/features/splash/splash_screen.dart';
import 'package:mobile/features/dev/component_gallery_screen.dart';

// Client Imports
import 'package:mobile/features/client/client_home_screen.dart';
import 'package:mobile/features/client/client_explore_screen.dart';
import 'package:mobile/features/client/client_worker_profile_screen.dart';
import 'package:mobile/features/client/client_booking_screens.dart';
import 'package:mobile/features/client/client_job_screens.dart';
import 'package:mobile/features/client/client_chat_screens.dart';
import 'package:mobile/features/client/client_account_screens.dart';

// Worker Imports
import 'package:mobile/features/worker/worker_landing_screens.dart';
import 'package:mobile/features/worker/worker_dashboard_screen.dart';
import 'package:mobile/features/worker/worker_job_screens.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    ref.listen(healthCheckProvider, (_, __) => notifyListeners());
  }
}

const _authOnlyRoutes = {
  '/welcome',
  '/sign-in',
  '/create-account',
  '/forgot-password',
  '/reset-password',
  '/worker/landing',
};

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    routes: [
      // Authentication / Onboarding Flow
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen()),
      GoRoute(path: '/create-account', builder: (context, state) => const CreateAccountScreen()),
      GoRoute(path: '/verify-phone', builder: (context, state) => const VerifyPhoneScreen()),
      GoRoute(path: '/location', builder: (context, state) => const LocationScreen()),
      GoRoute(path: '/choose-location', builder: (context, state) => const ChooseLocationScreen()),
      GoRoute(path: '/home', redirect: (context, state) => '/client/home'),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (context, state) => const ResetPasswordScreen()),

      // Dev-only
      if (kDebugMode)
        GoRoute(
          path: '/dev/gallery',
          builder: (context, state) => const ComponentGalleryScreen(),
        ),

      // Worker Onboarding
      GoRoute(path: '/worker/landing', builder: (context, state) => const WorkerLandingScreen()),
      GoRoute(path: '/worker/register', builder: (context, state) => const WorkerRegisterScreen()),
      GoRoute(path: '/worker/choose-plan', builder: (context, state) => const WorkerChoosePlanScreen()),
      GoRoute(path: '/worker/live', builder: (context, state) => const WorkerLiveScreen()),

      // CLIENT SHELL ROUTES
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ClientNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/home',
                builder: (context, state) => const ClientHomeScreen(),
              ),
            ],
          ),
          // Branch 1: Explore / Search
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/explore',
                builder: (context, state) => const ClientExploreScreen(),
                routes: [
                  GoRoute(
                    path: 'categories',
                    builder: (context, state) => const ClientCategoriesScreen(),
                  ),
                  GoRoute(
                    path: 'worker-profile',
                    builder: (context, state) => const ClientWorkerProfileScreen(),
                    routes: [
                      GoRoute(
                        path: 'booking-date-time',
                        builder: (context, state) => const ClientBookingDateTimeScreen(),
                      ),
                      GoRoute(
                        path: 'booking-details',
                        builder: (context, state) {
                          final data = state.extra as Map<String, dynamic>?;
                          return ClientBookingDetailsScreen(bookingData: data);
                        },
                      ),
                      GoRoute(
                        path: 'booking-confirm',
                        builder: (context, state) {
                          final data = state.extra as Map<String, dynamic>?;
                          return ClientBookingConfirmScreen(bookingData: data);
                        },
                      ),
                      GoRoute(
                        path: 'booking-success',
                        builder: (context, state) => const ClientBookingSuccessScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 2: Post Job
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/post-job',
                builder: (context, state) => const ClientPostJobScreen(),
                routes: [
                  GoRoute(
                    path: 'offers',
                    builder: (context, state) => const ClientJobOffersScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 3: Inbox / Chat
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/inbox',
                builder: (context, state) => const ClientInboxScreen(),
                routes: [
                  GoRoute(
                    path: 'chat',
                    builder: (context, state) => const ClientChatScreen(),
                    routes: [
                      GoRoute(
                        path: 'rate-review',
                        builder: (context, state) => const ClientRateReviewScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 4: Account settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/account',
                builder: (context, state) => const ClientAccountScreen(),
                routes: [
                  GoRoute(
                    path: 'bookings',
                    builder: (context, state) => const ClientMyBookingsScreen(),
                    routes: [
                      GoRoute(
                        path: 'detail',
                        builder: (context, state) => const ClientBookingDetailScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'favourites',
                    builder: (context, state) => const ClientFavouritesScreen(),
                  ),
                  GoRoute(
                    path: 'notifications',
                    builder: (context, state) => const ClientNotificationsScreen(),
                  ),
                  GoRoute(
                    path: 'help',
                    builder: (context, state) => const ClientHelpScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // WORKER SHELL ROUTES
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return WorkerNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Dashboard
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/worker/dashboard',
                builder: (context, state) => const WorkerDashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'incoming-request',
                    builder: (context, state) => const WorkerIncomingRequestScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 1: Job Board
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/worker/job-board',
                builder: (context, state) => const WorkerJobBoardScreen(),
                routes: [
                  GoRoute(
                    path: 'send-offer',
                    builder: (context, state) => const WorkerSendOfferScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 2: Jobs
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/worker/jobs',
                builder: (context, state) => const WorkerJobsScreen(),
                routes: [
                  GoRoute(
                    path: 'detail',
                    builder: (context, state) => const WorkerJobDetailScreen(),
                    routes: [
                      GoRoute(
                        path: 'complete',
                        builder: (context, state) => const WorkerCompleteJobScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 3: Inbox
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/worker/inbox',
                builder: (context, state) => const WorkerInboxScreen(),
                routes: [
                  GoRoute(
                    path: 'chat',
                    builder: (context, state) => const WorkerChatScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 4: Profile & Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/worker/profile',
                builder: (context, state) => const WorkerProfileTabScreen(),
                routes: [
                  GoRoute(
                    path: 'earnings',
                    builder: (context, state) => const WorkerEarningsDetailScreen(),
                  ),
                  GoRoute(
                    path: 'services',
                    builder: (context, state) => const WorkerServicesScreen(),
                  ),
                  GoRoute(
                    path: 'subscription',
                    builder: (context, state) => const WorkerSubscriptionScreen(),
                  ),
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const WorkerCalendarScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      // Dev-only routes bypass auth gating (debug builds only).
      if (kDebugMode && state.matchedLocation.startsWith('/dev/')) {
        return null;
      }

      final authState = ref.read(authNotifierProvider);
      final healthCheck = ref.read(healthCheckProvider);
      final location = state.matchedLocation;

      if (authState.isChecking || healthCheck.isLoading) {
        return location == '/splash' ? null : '/splash';
      }

      if (authState.isLoggedIn) {
        if (location.startsWith('/client') || location.startsWith('/worker') || location.startsWith('/worker/') || location == '/verify-phone' || location == '/location') {
          return null;
        }
        return '/client/home';
      }

      return _authOnlyRoutes.contains(location) ? null : '/sign-in';
    },
  );
});
