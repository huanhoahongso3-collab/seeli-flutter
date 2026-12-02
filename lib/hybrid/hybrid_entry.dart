import 'dart:async';
import 'dart:ui';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../core/app_store.dart';
import '../core/l10n.dart';
import '../ui/components.dart';
import '../ui/screens/connect_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/memories_screen.dart';
import '../ui/screens/profile_screens.dart';
import '../ui/screens/qr_screens.dart';
import '../ui/theme.dart';

/// Entrypoint for launching individual Flutter features from native Android/iOS hosts
/// while keeping existing screens in native code.
@pragma('vm:entry-point')
void hybridMain() {
  WidgetsFlutterBinding.ensureInitialized();
  final initialRoute = PlatformDispatcher.instance.defaultRouteName;
  runApp(HybridFeatureApp(initialFeature: initialRoute));
  unawaited(_bootstrapHybrid());
}

Future<void> _bootstrapHybrid() async {
  try {
    await initializeDateFormatting();
  } catch (_) {}
  await AppStore.shared.init();
}

class HybridBridge {
  static const MethodChannel _channel =
      MethodChannel('com.tunnaduong.seeli/bridge');

  static void register(void Function(String feature) onOpenFeature) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openFeature') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        final feature = args?['feature']?.toString();
        final token = args?['token']?.toString();
        final lang = args?['language']?.toString();
        if (token != null && token.isNotEmpty) {
          await AppStore.shared.api.setToken(token);
          AppStore.shared.isLoggedIn = true;
        }
        if (lang != null && lang.isNotEmpty) {
          await L10n.shared.setLanguage(AppLanguage.fromCode(lang));
        }
        if (feature != null && feature.isNotEmpty) {
          onOpenFeature(feature);
        }
      }
    });
  }

  static Future<void> closeFeature() async {
    try {
      await _channel.invokeMethod<void>('closeFeature');
    } catch (_) {
      await SystemNavigator.pop();
    }
  }
}

class HybridFeatureRegistry {
  static String normalize(String raw) {
    var name = raw.trim();
    if (name.startsWith('feature:')) {
      name = name.substring('feature:'.length);
    }
    if (name.startsWith('/')) {
      name = name.substring(1);
    }
    return name;
  }

  static Widget build(String feature) {
    final name = normalize(feature);
    return switch (name) {
      'memories' => const MemoriesScreen(),
      'connect' => const ConnectScreen(),
      'profile' => const ProfileScreen(),
      'settings' => const SettingsScreen(),
      'scan' => const QRScanScreen(),
      'myqr' => const MyQRScreen(),
      _ => const HomeScreen(),
    };
  }
}

class HybridFeatureApp extends StatefulWidget {
  final String initialFeature;
  const HybridFeatureApp({super.key, required this.initialFeature});

  @override
  State<HybridFeatureApp> createState() => _HybridFeatureAppState();
}

class _HybridFeatureAppState extends State<HybridFeatureApp> {
  late String _feature = widget.initialFeature;

  @override
  void initState() {
    super.initState();
    HybridBridge.register((next) {
      if (mounted) setState(() => _feature = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        return DynamicColorBuilder(
          builder: (lightDyn, darkDyn) {
            final useDyn = store.dynamicColor;
            return MaterialApp(
              title: 'SEELI',
              debugShowCheckedModeBanner: false,
              locale: L10n.shared.language.locale,
              supportedLocales:
                  AppLanguage.values.map((l) => l.locale).toList(),
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              themeMode: store.themeMode,
              theme: SeeliTheme.buildTheme(
                Brightness.light,
                dynamicScheme: useDyn ? lightDyn : null,
              ),
              darkTheme: SeeliTheme.buildTheme(
                Brightness.dark,
                dynamicScheme: useDyn ? darkDyn : null,
              ),
              home: PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) HybridBridge.closeFeature();
                },
                child: store.initialized
                    ? HybridFeatureRegistry.build(_feature)
                    : Scaffold(
                        backgroundColor: SeeliColors.light.bg,
                        body: const Center(child: EyeLogo(size: 44)),
                      ),
              ),
            );
          },
        );
      },
    );
  }
}
