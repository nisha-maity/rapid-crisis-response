import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError('iOS not configured');
      case TargetPlatform.macOS:
        throw UnsupportedError('macOS not configured');
      case TargetPlatform.windows:
        throw UnsupportedError('Windows not configured');
      case TargetPlatform.linux:
        throw UnsupportedError('Linux not configured');
      default:
        throw UnsupportedError('Unsupported platform');
    }
  }

  // 🌐 WEB CONFIG
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBhXTt_FpUqtUdIQm_xEHBPZyCp1MYD4ng',
    appId: '1:565648191879:web:2341533b123f1ed8386322',
    messagingSenderId: '565648191879',
    projectId: 'rapid-crisis-response-831d3',
    authDomain: 'rapid-crisis-response-831d3.firebaseapp.com',
    storageBucket: 'rapid-crisis-response-831d3.firebasestorage.app',
  );

  // 🤖 ANDROID CONFIG
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAAjdipwSMhvGBwn8Fy713BftyfD_C3Thk',
    appId: '1:565648191879:android:7b8d6cf4e031759d386322',
    messagingSenderId: '565648191879',
    projectId: 'rapid-crisis-response-831d3',
    storageBucket: 'rapid-crisis-response-831d3.firebasestorage.app',
  );
}