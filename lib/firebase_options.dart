// Generated from android/app/google-services.json & ios/Runner/GoogleService-Info.plist
// Replace with your own via: flutterfire configure
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return android;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyD6JqaDaJI-xUwFShAjTOwd63rpNE3AJjM',
    appId: '1:1007219918966:android:63ec23733f6dc2216bf757',
    messagingSenderId: '1007219918966',
    projectId: 'whatsapp-clone-7a78c',
    storageBucket: 'whatsapp-clone-7a78c.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDxaUXWZs4Fkfo2IGbneHDSDGDrshMLYSU',
    appId: '1:1007219918966:ios:073839fdb12829046bf757',
    messagingSenderId: '1007219918966',
    projectId: 'whatsapp-clone-7a78c',
    storageBucket: 'whatsapp-clone-7a78c.appspot.com',
    iosBundleId: 'com.tauseef.whatsappclone',
  );
}
