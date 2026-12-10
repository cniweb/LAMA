import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/network/lama_network.dart';
import 'package:lama_mobile/screens/home_screen.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: LamaColors.slate950,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  ServerConfigStore? configStore;
  try {
    configStore = await ServerConfigStore.load();
  } catch (_) {
    // Graceful fallback if platform storage is unavailable.
  }

  final defaultRoute =
      WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  final initialRoomCode =
      defaultRoute != '/' ? parseRoomCodeFromInput(defaultRoute) : null;

  runApp(
    LamaMobileApp(
      configStore: configStore,
      initialRoomCode: initialRoomCode,
    ),
  );
}

/// Root Flutter application widget for L.A.M.A. (Android & iOS).
class LamaMobileApp extends StatelessWidget {
  const LamaMobileApp({
    super.key,
    this.configStore,
    this.initialRoomCode,
    this.initialMode,
  });

  final ServerConfigStore? configStore;
  final String? initialRoomCode;
  final PlayMode? initialMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'L.A.M.A.',
      debugShowCheckedModeBanner: false,
      theme: LamaTheme.darkTheme,
      onGenerateRoute: (settings) {
        final routeRoomCode = settings.name != null && settings.name != '/'
            ? parseRoomCodeFromInput(settings.name!)
            : null;
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => HomeScreen(
            configStore: configStore,
            initialRoomCode: routeRoomCode ?? initialRoomCode,
            initialMode: initialMode,
          ),
        );
      },
    );
  }
}
