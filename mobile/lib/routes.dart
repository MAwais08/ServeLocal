/// Named routes for every screen of the ServLocal v2 design board.
abstract final class Routes {
  // Onboarding & auth
  static const splash = '/';
  static const signIn = '/sign-in';
  static const forgotPassword = '/forgot-password';
  static const createAccount = '/create-account';
  static const clientSignup = '/create-account/client';
  static const verifyPhone = '/verify-phone';
  static const confirmPhone = '/confirm-phone';
  static const preferences = '/preferences';

  // Client
  static const home = '/home';
  static const categories = '/categories';
  static const explore = '/explore';
  static const proProfile = '/pro-profile';
  static const bookingTime = '/booking/time';
  static const bookingDetails = '/booking/details';
  static const bookingConfirm = '/booking/confirm';
  static const bookingConfirmed = '/booking/confirmed';
  static const bookingProposal = '/booking/proposal';
  static const postJob = '/post-job';
  static const clientJobs = '/client-jobs';
  static const jobOffers = '/job-offers';
  static const messages = '/messages';
  static const chat = '/chat';
  static const review = '/review';
  static const account = '/account';
  static const bookings = '/bookings';
  static const myBookings = '/my-bookings';
  static const bookingDetail = '/booking-detail';
  static const favourites = '/favourites';
  static const notifications = '/notifications';
  static const support = '/support';
  static const savedAddresses = '/saved-addresses';
  static const settings = '/settings';
  static const reviews = '/reviews';
  static const clientReviews = '/client-reviews';
  static const editProfile = '/edit-profile';
  static const language = '/language';
  static const currency = '/currency';
  static const appearance = '/appearance';
  static const changePassword = '/change-password';
  static const privacyPolicy = '/privacy-policy';
  static const termsPolicies = '/terms-policies';
  static const call = '/call';

  // Worker
  static const workerLanding = '/worker/landing';
  static const workerRegistration = '/worker/registration';
  static const workerPlan = '/worker/plan';
  static const workerLive = '/worker/live';
  static const workerDashboard = '/worker/dashboard';
  static const incomingRequest = '/worker/incoming-request';
  static const jobBoard = '/worker/job-board';
  static const sendOffer = '/worker/send-offer';
  static const workerJobs = '/worker/jobs';
  static const workerJobDetail = '/worker/job-detail';
  static const completeJob = '/worker/complete-job';
  static const earnings = '/worker/earnings';
  static const calendar = '/worker/calendar';
  static const servicesPricing = '/worker/services';
  static const subscription = '/worker/subscription';
  static const workerProfile = '/worker/profile';
  static const editPublicProfile = '/worker/edit-profile';
  static const verification = '/worker/verification';
  static const updatePayment = '/worker/update-payment';
  static const createGig = '/worker/create-gig';
  static const workerGigDetail = '/worker/gig-detail';
}
