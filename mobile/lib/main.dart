import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_routes.dart';
import 'firebase_options.dart';
import 'routes.dart';
import 'state/app_state.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      await FirebaseAuth.instance.setSettings(appVerificationDisabledForTesting: true);
    }
  } catch (_) {}
  runApp(const ServLocalApp());
}

/// ServLocal — local services marketplace. Zero commission, cash direct.
class ServLocalApp extends StatelessWidget {
  const ServLocalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionState()),
        ChangeNotifierProvider(create: (_) => SignupController()),
        ChangeNotifierProvider(create: (_) => BookingController()),
        ChangeNotifierProvider(create: (_) => JobController()),
        ChangeNotifierProvider(create: (_) => CatalogController()),
        ChangeNotifierProvider(create: (_) => AddressController()),
        ChangeNotifierProvider(create: (_) => WorkerProfileController()),
        ChangeNotifierProvider(create: (_) => ChatController()),
        ChangeNotifierProvider(create: (_) => PreferencesController()),
        ChangeNotifierProvider(create: (_) => VerificationController()),
        ChangeNotifierProvider(create: (_) => PaymentController()),
        ChangeNotifierProvider(create: (_) => CalendarController()),
        ChangeNotifierProvider(create: (_) => GigController()),
      ],
      child: Builder(
        builder: (context) {
          final themeMode = context.watch<PreferencesController>().themeMode;
          return MaterialApp(
            title: 'ServLocal',
            debugShowCheckedModeBanner: false,
            theme: SL.theme(),
            darkTheme: SL.darkTheme(),
            themeMode: themeMode,
            initialRoute: Routes.splash,
            routes: appRoutes,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              // Accessibility: honour the user's text-size setting but cap it so
              // large fonts never break fixed-height chrome.
              final scaled = MediaQuery(
                data: mq.copyWith(
                  textScaler: mq.textScaler.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3),
                ),
                child: child ?? const SizedBox.shrink(),
              );
              // Phones: full-bleed. Tablet / desktop: centre a phone-width column on
              // a neutral backdrop instead of stretching the mobile layout wide.
              if (mq.size.width < 600) return scaled;
              return ColoredBox(
                color: const Color(0xFF0C171C),
                child: Center(
                  child: Container(
                    width: 428,
                    height: double.infinity,
                    decoration: const BoxDecoration(
                      color: SL.bg,
                      boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 42)],
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: scaled,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
