import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'firebase_options.dart';
import 'package:ihtiyacim/features/auth/aut_gate.dart';
import 'splash_page.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(
    RemoteMessage message,
    ) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
}

bool get _isIOS =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

Future<void> _saveUserFcmToken() async {
  try {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    if (_isIOS) {
      String? apnsToken;

      for (int i = 0; i < 10; i++) {
        apnsToken =
        await FirebaseMessaging.instance.getAPNSToken();

        if (apnsToken != null) break;

        await Future.delayed(
          const Duration(seconds: 1),
        );
      }

      if (apnsToken == null) {
        debugPrint('APNS TOKEN HENUZ HAZIR DEGIL');
        return;
      }
    }

    final token =
    await FirebaseMessaging.instance.getToken();

    if (token == null) return;

    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      return;
    }

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({
      'fcmToken': token,
      'notificationsEnabled': true,
      'notificationSettings': {
        'general': true,
        'messages': true,
        'discounts': true,
        'newPosts': true,
        'pets': true,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

  } catch (e) {
    debugPrint('FCM TOKEN ERROR: $e');
  }
}

Future<void> _setupNotifications() async {
  try {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.instance.onTokenRefresh.listen(
          (newToken) async {
        try {
          final user =
              FirebaseAuth.instance.currentUser;

          if (user != null) {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .set({
              'fcmToken': newToken,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          }
        } catch (e) {
          debugPrint('TOKEN REFRESH ERROR: $e');
        }
      },
      onError: (Object error) {
        debugPrint('TOKEN STREAM ERROR: $error');
      },
    );

    FirebaseAuth.instance.authStateChanges().listen(
          (user) {
        if (user != null) {
          unawaited(_saveUserFcmToken());
        }
      },
      onError: (Object error) {
        debugPrint('AUTH STREAM ERROR: $error');
      },
    );

    FirebaseMessaging.onMessage.listen(
          (RemoteMessage message) {
        debugPrint('Uygulama acikken bildirim geldi');
      },
    );

    FirebaseMessaging.onMessageOpenedApp.listen(
          (RemoteMessage message) {
        debugPrint('Bildirime tiklandi');
      },
    );

  } catch (e) {
    debugPrint('NOTIFICATION SETUP ERROR: $e');
  }
}

Future<void> _initializeAds() async {
  if (kIsWeb) return;

  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }

  try {
    await MobileAds.instance.initialize();
    debugPrint('ADMOB BASLATILDI');
  } catch (e) {
    debugPrint('ADMOB INITIALIZATION ERROR: $e');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, stackTrace) {
    debugPrint('FIREBASE INITIALIZATION ERROR: $e');
    debugPrintStack(stackTrace: stackTrace);

    runApp(const StartupErrorApp());
    return;
  }

  try {
    FirebaseMessaging.onBackgroundMessage(
      _firebaseMessagingBackgroundHandler,
    );
  } catch (e) {
    debugPrint('BACKGROUND MESSAGING ERROR: $e');
  }

  runApp(const MyApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeAds());

    Future.delayed(
      const Duration(milliseconds: 800),
          () async {
        await _setupNotifications();
      },
    );
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const SplashPage(
        nextPage: AuthGate(),
      ),
    );
  }
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFF0F4FF),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 76,
                    color: Color(0xFF246BFF),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'DİLEDİĞİN',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Uygulama şu anda başlatılamadı. '
                        'Lütfen internet bağlantınızı kontrol '
                        'edip uygulamayı yeniden açınız.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}