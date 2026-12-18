// Android-only Firebase options for the isolated VOX LIVE staging build.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'VOX LIVE staging is registered for Android only. '
        'Use the production branch for web builds.',
      );
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'VOX LIVE staging iOS app has not been registered in Firebase yet.',
        );
      default:
        throw UnsupportedError(
          'VOX LIVE staging is currently supported on Android only.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyANBhPvDV9s2YxFHCSEOCk5CQa21SBpZ6c',
    appId: '1:64320567526:android:4227e5b0c3ce3fe3e2a327',
    messagingSenderId: '64320567526',
    projectId: 'vox-live-staging',
    storageBucket: 'vox-live-staging.firebasestorage.app',
  );
}
