import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with `Firebase.initializeApp`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBjZ-xfIMn5YcKIRPTWeNhnujIwEHkkurk',
    appId: '1:151717517423:web:cf056540115eebfed2d59a',
    messagingSenderId: '151717517423',
    projectId: 'servlocal-85256',
    authDomain: 'servlocal-85256.firebaseapp.com',
    storageBucket: 'servlocal-85256.firebasestorage.app',
    measurementId: 'G-6WJ4E9JY95',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBjZ-xfIMn5YcKIRPTWeNhnujIwEHkkurk',
    appId: '1:151717517423:android:cf056540115eebfed2d59a',
    messagingSenderId: '151717517423',
    projectId: 'servlocal-85256',
    storageBucket: 'servlocal-85256.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBjZ-xfIMn5YcKIRPTWeNhnujIwEHkkurk',
    appId: '1:151717517423:ios:cf056540115eebfed2d59a',
    messagingSenderId: '151717517423',
    projectId: 'servlocal-85256',
    storageBucket: 'servlocal-85256.firebasestorage.app',
    iosBundleId: 'com.example.servlocal',
  );
}
