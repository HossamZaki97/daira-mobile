import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Crash reports through Firebase Crashlytics, in store (release) builds only.
///
/// No user identifiers are attached: no phone, email, name or account id. The report holds the
/// error, the stack trace, the device model and the app version, as described on the privacy page.
Future<void> initCrashReports(bool firebaseReady) async {
  if (!firebaseReady) return;
  try {
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
    if (!kReleaseMode) return;
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (error) {
    debugPrint('[crash] reports not started: $error');
  }
}
