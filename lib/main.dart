import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/app_store.dart';
import 'core/l10n.dart';
import 'core/models.dart';
import 'ui/components.dart';
import 'ui/screens/auth_screens.dart';
import 'ui/screens/camera_screen.dart';
import 'ui/screens/comment_thread_sheet.dart';
import 'ui/screens/connect_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/memories_screen.dart';
import 'ui/screens/post_screens.dart';
import 'ui/screens/profile_screens.dart';
import 'ui/screens/qr_screens.dart';
import 'ui/screens/reunion_screen.dart';
import 'ui/screens/survey_sheet.dart';
import 'ui/screens/whats_new_sheet.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SeeliApp());
  unawaited(_bootstrap());
}

Future<void> _bootstrap() async {
  try {
    await initializeDateFormatting();
  } catch (_) {}
  await AppStore.shared.init();
}

class SeeliApp extends StatefulWidget {
  const SeeliApp({super.key});

  @override
  State<SeeliApp> createState() => _SeeliAppState();
}

class _SeeliAppState extends State<SeeliApp> with WidgetsBindingObserver {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        AppStore.shared.handleDeepLink(initial.toString());
      }
      _linkSub = _appLinks.uriLinkStream.listen((uri) {
        AppStore.shared.handleDeepLink(uri.toString());
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final store = AppStore.shared;
    if (state == AppLifecycleState.resumed) {
      store.refreshClock();
      store.refresh();
      store.loadSurvey();
    } else if (state == AppLifecycleState.paused) {
      store.updateWidgets();
      store.forgetOncePhotos();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSub?.cancel();
    super.dispose();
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
              home: const _RootView(),
            );
          },
        );
      },
    );
  }
}

class _RootView extends StatefulWidget {
  const _RootView();

  @override
  State<_RootView> createState() => _RootViewState();
}

class _RootViewState extends State<_RootView> {
  bool _showSignUp = false;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    AppStore.shared.addListener(_checkOverlays);
    Future.delayed(const Duration(milliseconds: 600), _checkOverlays);
  }

  void _checkOverlays() {
    if (!mounted) return;
    final store = AppStore.shared;
    if (store.isLoggedIn && _showSignUp) {
      setState(() => _showSignUp = false);
    }
    if (_sheetOpen || !store.isLoggedIn || store.welcomePending) return;

    if (store.pendingInvite != null) {
      final inv = store.pendingInvite!;
      store.pendingInvite = null;
      _openSheet(AddFriendSheet(invite: inv));
      return;
    }

    if (store.openCommentsMomentId != null) {
      final id = store.openCommentsMomentId!;
      store.openCommentsMomentId = null;
      _openSheet(CommentThreadSheet(momentId: id));
      return;
    }

    if (store.dueSurvey != null) {
      final survey = store.dueSurvey!;
      store.dueSurvey = null;
      _openSheet(SurveySheet(survey: survey));
      return;
    }

    if (store.whatsNewSeen != WhatsNewSheet.currentVersion) {
      _openSheet(
        const WhatsNewSheet(),
        onClosed: () => store.markWhatsNewSeen(WhatsNewSheet.currentVersion),
      );
    }
  }

  Future<void> _openSheet(Widget sheet, {VoidCallback? onClosed}) async {
    _sheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => sheet,
      );
    } finally {
      _sheetOpen = false;
      onClosed?.call();
    }
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverlays());
    }
  }

  @override
  void dispose() {
    AppStore.shared.removeListener(_checkOverlays);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        if (!store.initialized) {
          final c = SeeliColors.of(context);
          return Scaffold(
            backgroundColor: c.bg,
            body: const Center(child: EyeLogo(size: 44)),
          );
        }
        if (!store.isLoggedIn) {
          if (_showSignUp) {
            return SignUpScreen(
                onBack: () => setState(() => _showSignUp = false));
          }
          return LoginScreen(
              onSignUp: () => setState(() => _showSignUp = true));
        }

        if (store.welcomePending) {
          return AccountCreatedScreen(
            onContinue: () {
              store.welcomePending = false;
              store.refreshClock();
            },
          );
        }

        return PopScope(
          canPop: store.path.isEmpty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && store.path.isNotEmpty) {
              store.pop();
            }
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(
              key: ValueKey(store.path.map((r) => r.routeKey).join('/')),
              child: _buildRoute(store.path.isEmpty ? null : store.path.last),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRoute(SeeliRoute? route) {
    if (route == null) return const HomeScreen();
    return switch (route) {
      CameraRoute() => const CameraScreen(),
      PostRoute() => const PostScreen(),
      AudienceRoute() => const AudienceScreen(),
      PostedRoute() => const PostedScreen(),
      ConnectRoute() => const ConnectScreen(),
      MemoriesRoute() => const MemoriesScreen(),
      ProfileRoute() => const ProfileScreen(),
      FriendsRoute() => const FriendsScreen(),
      FriendProfileRoute(:final id) => FriendProfileScreen(friendId: id),
      PrivacyRoute() => const PrivacyScreen(),
      SettingsRoute() => const SettingsScreen(),
      VerifiedRoute() => const VerifiedScreen(),
      RequestsRoute() => const FriendRequestsScreen(),
      ScanRoute() => const QRScanScreen(),
      MyQRRoute() => const MyQRScreen(),
      ReunionRoute(:final id) => ReunionScreen(momentId: id),
      MomentDetailRoute(:final id) => ReunionScreen(momentId: id),
    };
  }
}
