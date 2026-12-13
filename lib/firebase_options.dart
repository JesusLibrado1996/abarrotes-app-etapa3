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
        throw UnsupportedError(
          'DefaultFirebaseOptions no configurado para Android aún.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions no soportado en esta plataforma.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDnetM-EpqFUYtrqIP-3705geYun7LtZZo',
    appId: '1:718244665459:web:35c3f5e5fe0955860e3206',
    messagingSenderId: '718244665459',
    projectId: 'abarrotes-app-e0a8d',
    authDomain: 'abarrotes-app-e0a8d.firebaseapp.com',
    storageBucket: 'abarrotes-app-e0a8d.firebasestorage.app',
  );
}