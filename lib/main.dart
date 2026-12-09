import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/api/api_client.dart';
import 'core/api/client_info.dart';
import 'core/config.dart';
import 'core/providers.dart';
import 'core/crash_reports.dart';
import 'core/push.dart';
import 'core/remote_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final builtIn = AppConfig.environment();
  final firebase = await initFirebase();
  await initCrashReports(firebase);
  final preferences = await SharedPreferences.getInstance();
  // Settings outside our server (Firebase Remote Config): a new server address, or an outage message.
  final remote = await RemoteSettings.load(preferences, firebase: firebase);
  // Store builds follow a new address from Remote Config; development builds keep their local server.
  final config = kReleaseMode && remote.apiBaseUrl != null
      ? AppConfig(remote.apiBaseUrl!, scopeOrigin: builtIn.scope)
      : builtIn;
  final info = await ClientInfo.load();
  final api = ApiClient(config, SecureSessionVault(config.scope), info);
  await api.restore();
  runApp(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(preferences),
        clientInfoProvider.overrideWithValue(info),
        apiProvider.overrideWithValue(api),
        firebaseReadyProvider.overrideWithValue(firebase),
        remoteSettingsProvider.overrideWithValue(remote),
      ],
      child: const DairaApp(),
    ),
  );
}
