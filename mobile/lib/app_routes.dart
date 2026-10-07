import 'package:flutter/material.dart';

import 'routes.dart';
import 'screens/auth/confirm_phone_screen.dart';
import 'screens/auth/create_account_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/preferences_screen.dart';
import 'screens/auth/role_picker_screen.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/verify_phone_screen.dart';
import 'screens/client/account_screen.dart';
import 'screens/client/appearance_screen.dart';
import 'screens/client/booking_confirm_screen.dart';
import 'screens/client/booking_confirmed_screen.dart';
import 'screens/client/booking_detail_screen.dart';
import 'screens/client/booking_details_screen.dart';
import 'screens/client/booking_proposal_screen.dart';
import 'screens/client/booking_time_screen.dart';
import 'screens/client/bookings_screen.dart';
import 'screens/client/call_screen.dart';
import 'screens/client/categories_screen.dart';
import 'screens/client/change_password_screen.dart';
import 'screens/client/chat_screen.dart';
import 'screens/client/client_jobs_screen.dart';
import 'screens/client/currency_screen.dart';
import 'screens/client/edit_profile_screen.dart';
import 'screens/client/explore_screen.dart';
import 'screens/client/favourites_screen.dart';
import 'screens/client/home_screen.dart';
import 'screens/client/job_offers_screen.dart';
import 'screens/client/language_screen.dart';
import 'screens/client/messages_screen.dart';
import 'screens/client/my_bookings_screen.dart';
import 'screens/client/notifications_screen.dart';
import 'screens/client/post_job_screen.dart';
import 'screens/client/privacy_policy_screen.dart';
import 'screens/client/pro_profile_screen.dart';
import 'screens/client/review_screen.dart';
import 'screens/client/client_reviews_screen.dart';
import 'screens/client/reviews_screen.dart';
import 'screens/client/saved_addresses_screen.dart';
import 'screens/client/settings_screen.dart';
import 'screens/client/support_screen.dart';
import 'screens/client/terms_screen.dart';
import 'screens/worker/calendar_screen.dart';
import 'screens/worker/complete_job_screen.dart';
import 'screens/worker/create_gig_screen.dart';
import 'screens/worker/earnings_screen.dart';
import 'screens/worker/edit_public_profile_screen.dart';
import 'screens/worker/incoming_request_screen.dart';
import 'screens/worker/send_offer_screen.dart';
import 'screens/worker/services_pricing_screen.dart';
import 'screens/worker/subscription_screen.dart';
import 'screens/worker/update_payment_screen.dart';
import 'screens/worker/verification_screen.dart';
import 'screens/worker/worker_dashboard_screen.dart';
import 'screens/worker/worker_gig_details_screen.dart';
import 'screens/worker/worker_job_detail_screen.dart';
import 'screens/worker/worker_jobs_screen.dart';
import 'screens/worker/worker_landing_screen.dart';
import 'screens/worker/worker_live_screen.dart';
import 'screens/worker/worker_plan_screen.dart';
import 'screens/worker/worker_profile_screen.dart';
import 'screens/worker/worker_registration_screen.dart';

/// The full route table. Pushes use the theme's page transition (a smooth
/// iOS-style slide); bottom-nav tab switches use [fadeTabRoute] instead so
/// peer tabs cross-fade rather than sliding like a new page.
final Map<String, WidgetBuilder> appRoutes = {
  // Onboarding & auth
  Routes.splash: (_) => const SplashScreen(),
  Routes.signIn: (_) => const SignInScreen(),
  Routes.forgotPassword: (_) => const ForgotPasswordScreen(),
  Routes.createAccount: (_) => const RolePickerScreen(),
  Routes.clientSignup: (_) => const CreateAccountScreen(),
  Routes.verifyPhone: (_) => const VerifyPhoneScreen(),
  Routes.confirmPhone: (_) => const ConfirmPhoneScreen(),
  Routes.preferences: (_) => const PreferencesScreen(),
  // Client
  Routes.home: (_) => const HomeScreen(),
  Routes.categories: (_) => const CategoriesScreen(),
  Routes.explore: (_) => const ExploreScreen(),
  Routes.proProfile: (_) => const ProProfileScreen(),
  Routes.bookingTime: (_) => const BookingTimeScreen(),
  Routes.bookingDetails: (_) => const BookingDetailsScreen(),
  Routes.bookingConfirm: (_) => const BookingConfirmScreen(),
  Routes.bookingConfirmed: (_) => const BookingConfirmedScreen(),
  Routes.bookingProposal: (_) => const BookingProposalScreen(),
  Routes.postJob: (_) => const PostJobScreen(),
  Routes.clientJobs: (_) => const ClientJobsScreen(),
  Routes.jobOffers: (_) => const JobOffersScreen(),
  Routes.messages: (_) => const MessagesScreen(),
  Routes.chat: (_) => const ChatScreen(),
  Routes.review: (_) => const ReviewScreen(),
  Routes.account: (_) => const AccountScreen(),
  Routes.bookings: (_) => const BookingsScreen(),
  Routes.myBookings: (_) => const MyBookingsScreen(),
  Routes.bookingDetail: (_) => const BookingDetailScreen(),
  Routes.favourites: (_) => const FavouritesScreen(),
  Routes.notifications: (_) => const NotificationsScreen(),
  Routes.support: (_) => const SupportScreen(),
  Routes.savedAddresses: (_) => const SavedAddressesScreen(),
  Routes.settings: (_) => const SettingsScreen(),
  Routes.reviews: (_) => const ReviewsScreen(),
  Routes.clientReviews: (_) => const ClientReviewsScreen(),
  Routes.editProfile: (_) => const EditProfileScreen(),
  Routes.language: (_) => const LanguageScreen(),
  Routes.currency: (_) => const CurrencyScreen(),
  Routes.appearance: (_) => const AppearanceScreen(),
  Routes.changePassword: (_) => const ChangePasswordScreen(),
  Routes.privacyPolicy: (_) => const PrivacyPolicyScreen(),
  Routes.termsPolicies: (_) => const TermsScreen(),
  Routes.call: (_) => const CallScreen(),
  // Worker
  Routes.workerLanding: (_) => const WorkerLandingScreen(),
  Routes.workerRegistration: (_) => const WorkerRegistrationScreen(),
  Routes.workerPlan: (_) => const WorkerPlanScreen(),
  Routes.workerLive: (_) => const WorkerLiveScreen(),
  Routes.workerDashboard: (_) => const WorkerDashboardScreen(),
  Routes.incomingRequest: (_) => const IncomingRequestScreen(),
  Routes.jobBoard: (_) => const WorkerJobsScreen(initialSegment: JobsSegment.jobBoard),
  Routes.sendOffer: (_) => const SendOfferScreen(),
  Routes.workerJobs: (_) => const WorkerJobsScreen(),
  Routes.workerJobDetail: (_) => const WorkerJobDetailScreen(),
  Routes.completeJob: (_) => const CompleteJobScreen(),
  Routes.earnings: (_) => const EarningsScreen(),
  Routes.calendar: (_) => const CalendarScreen(),
  Routes.servicesPricing: (_) => const ServicesPricingScreen(),
  Routes.subscription: (_) => const SubscriptionScreen(),
  Routes.workerProfile: (_) => const WorkerProfileScreen(),
  Routes.editPublicProfile: (_) => const EditPublicProfileScreen(),
  Routes.verification: (_) => const VerificationScreen(),
  Routes.updatePayment: (_) => const UpdatePaymentScreen(),
  Routes.createGig: (_) => const CreateGigScreen(),
  Routes.workerGigDetail: (_) => const WorkerGigDetailsScreen(),
};

/// A quick cross-fade route for switching bottom-nav tabs. Tabs are peers, so
/// they should fade — not slide in like a pushed page.
Route<void> fadeTabRoute(String name) {
  final builder = appRoutes[name]!;
  return PageRouteBuilder<void>(
    settings: RouteSettings(name: name),
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child),
  );
}
