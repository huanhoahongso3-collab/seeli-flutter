import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';
import 'l10n.dart';
import 'models.dart';
import 'services.dart';

class AppStore extends ChangeNotifier {
  static final AppStore shared = AppStore._();
  AppStore._();

  final ApiClient api = ApiClient.shared;

  // Navigation & Auth state
  final List<SeeliRoute> path = [];
  bool isLoggedIn = false;
  bool initialized = false;
  bool welcomePending = false;
  bool isRefreshing = false;

  // Core data
  UserAccount? account;
  List<Moment> moments = [];
  List<Friend> friends = [];
  List<FriendPost> friendPosts = [];
  List<PublicUser> blocked = [];
  List<PendingUpload> outbox = [];
  List<ActivityItem> activity = [];
  FriendRequests friendRequests = const FriendRequests();
  DailyLimits? dailyLimits;

  // Ephemeral once-only friend photo cache (RAM + temp video files)
  final Map<String, Uint8List> onceImages = {};
  final Map<String, String> onceLiveFiles = {};
  final Set<String> _loadingOnce = {};

  // Preferences
  Audience defaultAudience = Audience.onlyMe;
  bool notificationsEnabled = true;
  bool friendPushEnabled = true;
  bool demoMode = false;
  bool serverAllowsDemo = false;
  bool liveCaptureEnabled = false;
  bool dynamicColor = false;
  String appearance = 'system'; // system | light | dark
  String? whatsNewSeen;
  DateTime? connectSeenAt;

  // Transient UI state
  Draft? activeDraft;
  FriendInvite? pendingInvite;
  SurveyDue? dueSurvey;
  String? openCommentsMomentId;
  int commentsVersion = 0;
  DateTime now = DateTime.now().toUtc();

  Directory? _docsDir;
  Directory? _outboxDir;
  String? _fcmToken;
  String? _pendingDeepLink;
  int _sessionGeneration = 0;
  bool _clearingSession = false;
  bool _flushingOutbox = false;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  ThemeMode get themeMode {
    switch (appearance) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  List<Moment> get allMoments {
    final pendingMoments = outbox
        .map(
          (p) => Moment(
            id: p.id,
            note: p.note,
            placeName: p.placeName,
            audience: p.audience,
            createdAt: p.createdAt,
            revealAt: p.createdAt.add(
              p.demo ? const Duration(minutes: 1) : const Duration(days: 30),
            ),
            isPending: true,
            futureNote: p.futureNote,
          ),
        )
        .toList();
    final combined = [...pendingMoments, ...moments];
    combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return combined;
  }

  List<Moment> get dueMoments => moments
      .where((m) => !m.isRevealed && !m.revealAt.isAfter(now))
      .toList()
    ..sort((a, b) => a.revealAt.compareTo(b.revealAt));

  int get sleepingCount =>
      allMoments.where((m) => !m.isRevealed && m.revealAt.isAfter(now)).length;

  int get connectBadgeCount {
    final unseenPosts = friendPosts
        .where(
          (p) =>
              p.viewedAt == null &&
              (connectSeenAt == null || p.createdAt.isAfter(connectSeenAt!)),
        )
        .length;
    return unseenPosts + friendRequests.incoming.length;
  }

  Future<void> init() async {
    try {
      try {
        await L10n.shared.init().timeout(const Duration(seconds: 3));
      } catch (_) {}
      try {
        await api.init().timeout(const Duration(seconds: 3));
      } catch (_) {}
      api.onUnauthorized = clearSession;

      try {
        _docsDir = await getApplicationDocumentsDirectory()
            .timeout(const Duration(seconds: 3));
        _outboxDir = Directory('${_docsDir!.path}/outbox');
        if (!await _outboxDir!.exists()) {
          await _outboxDir!.create(recursive: true);
        }
      } catch (_) {}

      try {
        await _loadPrefs().timeout(const Duration(seconds: 3));
      } catch (_) {}
      try {
        await _loadCache().timeout(const Duration(seconds: 3));
      } catch (_) {}
      isLoggedIn = api.isLoggedIn;

      try {
        await NotificationService.init(onSelectNotification: (payload) {
          if (payload != null) handleDeepLink(payload);
        }).timeout(const Duration(seconds: 3));
      } catch (_) {}

      unawaited(_initPushGracefully());

      try {
        _connSub = Connectivity().onConnectivityChanged.listen((results) {
          if (results.any((r) => r != ConnectivityResult.none)) {
            flushOutbox();
          }
        });
      } catch (_) {}

      if (isLoggedIn) {
        unawaited(refresh());
        unawaited(checkHealth());
        unawaited(loadSurvey());
      } else {
        unawaited(checkHealth());
      }
    } finally {
      initialized = true;
      if (isLoggedIn && _pendingDeepLink != null) {
        final link = _pendingDeepLink!;
        _pendingDeepLink = null;
        handleDeepLink(link);
      }
      notifyListeners();
    }
  }

  Future<void> _initPushGracefully() async {
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      _fcmToken = await messaging.getToken();
      if (_fcmToken != null && isLoggedIn) {
        unawaited(api.registerDevice(
          token: _fcmToken!,
          lang: L10n.shared.language.code,
        ));
      }
      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        _routePushData(initialMsg.data);
      }
      messaging.onTokenRefresh.listen((t) {
        _fcmToken = t;
        if (isLoggedIn) {
          unawaited(api.registerDevice(
            token: t,
            lang: L10n.shared.language.code,
          ));
        }
      });
      FirebaseMessaging.onMessage.listen((msg) {
        final type = msg.data['type']?.toString();
        final momentId = msg.data['momentId']?.toString();
        if ((type == 'comment' || type == 'comment_reply') &&
            momentId != null) {
          commentsVersion++;
          notifyListeners();
        }
        unawaited(refresh());
      });
      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        _routePushData(msg.data);
      });
    } catch (_) {
      // Firebase config (google-services.json / GoogleService-Info.plist) not present;
      // fall back cleanly to local notifications & refresh.
    }
  }

  void _routePushData(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    final momentId = data['momentId']?.toString();
    final friendId = data['friendId']?.toString();
    switch (type) {
      case 'friend_post':
        navigateTo([const ConnectRoute()]);
      case 'comment':
      case 'comment_reply':
        if (momentId != null) {
          openCommentsMomentId = momentId;
          commentsVersion++;
          notifyListeners();
        }
      case 'friend_request':
        navigateTo([const ConnectRoute(), const RequestsRoute()]);
      case 'friend_added':
        if (friendId != null) {
          navigateTo([
            const ProfileRoute(),
            const FriendsRoute(),
            FriendProfileRoute(friendId),
          ]);
        }
      default:
        navigateTo([]);
    }
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    appearance = prefs.getString('seeli.appearance') ?? 'system';
    dynamicColor = prefs.getBool('seeli.dynamicColor') ?? false;
    friendPushEnabled = prefs.getBool('seeli.friendPush') ?? true;
    notificationsEnabled = prefs.getBool('seeli.reunionPush') ?? true;
    demoMode = prefs.getBool('seeli.demoMode') ?? false;
    liveCaptureEnabled = prefs.getBool('seeli.liveOn') ?? false;
    whatsNewSeen = prefs.getString('seeli.whatsNewSeen');
    final aud = prefs.getString('seeli.defaultAudience');
    if (aud != null) defaultAudience = Audience.fromRaw(aud);
    final seenMs = prefs.getInt('seeli.connectSeenAt');
    if (seenMs != null) {
      connectSeenAt = DateTime.fromMillisecondsSinceEpoch(seenMs, isUtc: true);
    }
  }

  Future<void> setAppearance(String value) async {
    appearance = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('seeli.appearance', value);
    notifyListeners();
  }

  Future<void> setDynamicColor(bool value) async {
    dynamicColor = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seeli.dynamicColor', value);
    notifyListeners();
  }

  Future<void> setDefaultAudience(Audience aud) async {
    defaultAudience = aud;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('seeli.defaultAudience', aud.raw);
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool v) async {
    notificationsEnabled = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seeli.reunionPush', v);
    if (v) {
      await NotificationService.requestPermission();
      _scheduleReunions();
    } else {
      await NotificationService.cancelAll();
    }
    notifyListeners();
  }

  Future<void> setFriendPushEnabled(bool v) async {
    friendPushEnabled = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seeli.friendPush', v);
    notifyListeners();
  }

  Future<void> setDemoMode(bool v) async {
    demoMode = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seeli.demoMode', v);
    notifyListeners();
  }

  Future<void> setLiveCaptureEnabled(bool v) async {
    liveCaptureEnabled = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seeli.liveOn', v);
    notifyListeners();
  }

  Future<void> markWhatsNewSeen(String version) async {
    whatsNewSeen = version;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('seeli.whatsNewSeen', version);
    notifyListeners();
  }

  Future<void> markConnectSeen() async {
    connectSeenAt = DateTime.now().toUtc();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      'seeli.connectSeenAt',
      connectSeenAt!.millisecondsSinceEpoch,
    );
    notifyListeners();
  }

  Future<void> _loadCache() async {
    try {
      final file = File('${_docsDir!.path}/seeli-cache.json');
      if (!await file.exists()) return;
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (data['account'] != null) {
        account =
            UserAccount.fromJson(data['account'] as Map<String, dynamic>);
      }
      moments = (data['moments'] as List<dynamic>? ?? [])
          .map((e) => Moment.fromJson(e as Map<String, dynamic>))
          .toList();
      friends = (data['friends'] as List<dynamic>? ?? [])
          .map((e) => Friend.fromJson(e as Map<String, dynamic>))
          .toList();
      friendPosts = (data['friendPosts'] as List<dynamic>? ?? [])
          .map((e) => FriendPost.fromJson(e as Map<String, dynamic>))
          .toList();
      blocked = (data['blocked'] as List<dynamic>? ?? [])
          .map((e) => PublicUser.fromJson(e as Map<String, dynamic>))
          .toList();
      outbox = (data['outbox'] as List<dynamic>? ?? [])
          .map((e) => PendingUpload.fromJson(e as Map<String, dynamic>))
          .toList();
      activity = (data['activity'] as List<dynamic>? ?? [])
          .map((e) => ActivityItem.fromJson(e as Map<String, dynamic>))
          .toList();
      if (data['friendRequests'] != null) {
        friendRequests = FriendRequests.fromJson(
          data['friendRequests'] as Map<String, dynamic>,
        );
      }
    } catch (_) {}
  }

  Future<void> _ensureDirs() async {
    if (_docsDir != null && _outboxDir != null) return;
    _docsDir ??= await getApplicationDocumentsDirectory();
    _outboxDir = Directory('${_docsDir!.path}/outbox');
    if (!await _outboxDir!.exists()) {
      await _outboxDir!.create(recursive: true);
    }
  }

  Future<void> _saveCache() async {
    if (_docsDir == null) return;
    try {
      final payload = jsonEncode({
        if (account != null) 'account': account!.toJson(),
        'moments': moments.map((e) => e.toJson()).toList(),
        'friends': friends.map((e) => e.toJson()).toList(),
        'friendPosts': friendPosts.map((e) => e.toJson()).toList(),
        'blocked': blocked.map((e) => e.toJson()).toList(),
        'outbox': outbox.map((e) => e.toJson()).toList(),
        'activity': activity.map((e) => e.toJson()).toList(),
        'friendRequests': friendRequests.toJson(),
      });
      final tmp = File(
        '${_docsDir!.path}/seeli-cache-${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      final target = File('${_docsDir!.path}/seeli-cache.json');
      await tmp.writeAsString(payload, flush: true);
      await tmp.rename(target.path);
    } catch (_) {}
  }

  void upsertMoment(Moment moment) {
    final idx = moments.indexWhere((m) => m.id == moment.id);
    if (idx != -1) {
      moments[idx] = moment;
    } else {
      moments.insert(0, moment);
    }
    unawaited(_saveCache());
    unawaited(updateWidgets());
    notifyListeners();
  }

  void removeMoment(String id) {
    moments.removeWhere((m) => m.id == id);
    unawaited(_saveCache());
    unawaited(updateWidgets());
    notifyListeners();
  }

  void upsertFriend(Friend friend) {
    final idx = friends.indexWhere((f) => f.id == friend.id);
    if (idx != -1) {
      friends[idx] = friend;
      unawaited(_saveCache());
      notifyListeners();
    }
  }

  void updateAccount(UserAccount updated) {
    account = updated;
    unawaited(_saveCache());
    notifyListeners();
  }

  // --- Navigation ---
  void push(SeeliRoute route) {
    path.add(route);
    notifyListeners();
  }

  void pop() {
    if (path.isNotEmpty) {
      path.removeLast();
      notifyListeners();
    }
  }

  void popToRoot() {
    path.clear();
    notifyListeners();
  }

  void navigateTo(List<SeeliRoute> routes) {
    path
      ..clear()
      ..addAll(routes);
    notifyListeners();
  }

  void refreshClock() {
    now = DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> checkHealth() async {
    try {
      final h = await api.health();
      serverAllowsDemo = h.allowDemo;
      if (!serverAllowsDemo && demoMode) {
        demoMode = false;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadSurvey() async {
    if (!isLoggedIn) return;
    try {
      final s = await api.dueSurvey();
      if (s != null && s.questions.isNotEmpty) {
        dueSurvey = s;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> submitSurvey(int milestone, Map<String, dynamic> answers) async {
    await api.submitSurvey(milestone, answers);
    dueSurvey = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!isLoggedIn || isRefreshing) return;
    final gen = _sessionGeneration;
    isRefreshing = true;
    now = DateTime.now().toUtc();
    notifyListeners();
    try {
      await flushOutbox();
      final results = await Future.wait([
        api.me(),
        api.moments(),
        api.friends(),
        api.feed(),
        api.friendRequests(),
        api.blocks(),
        api.activity(),
      ]);
      if (gen != _sessionGeneration || !isLoggedIn) return;
      account = results[0] as UserAccount;
      moments = results[1] as List<Moment>;
      friends = results[2] as List<Friend>;
      friendPosts = results[3] as List<FriendPost>;
      friendRequests = results[4] as FriendRequests;
      blocked = results[5] as List<PublicUser>;
      activity = (results[6] as ActivityFeed).items;
      await _saveCache();
      _scheduleReunions();
      await updateWidgets();
    } catch (_) {
      // Keep cached data on network error
    } finally {
      isRefreshing = false;
      notifyListeners();
    }
  }

  void _scheduleReunions() {
    if (!notificationsEnabled) return;
    for (final m in moments) {
      if (!m.isRevealed && m.revealAt.isAfter(now)) {
        unawaited(NotificationService.scheduleReunion(m.id, m.revealAt));
      }
    }
  }

  Future<void> updateWidgets() async {
    try {
      final words = moments
          .where((m) => m.note.trim().isNotEmpty)
          .take(30)
          .map((m) => {
                'id': m.id,
                'note': m.note,
                'createdAt': m.createdAt.toIso8601String(),
              })
          .toList();
      final pendingReveals = moments
          .where((m) => !m.isRevealed)
          .map((m) => m.revealAt.toIso8601String())
          .toList();
      final snapshot = jsonEncode({
        'loggedIn': isLoggedIn,
        'sleepingCount': sleepingCount,
        'dueCount': dueMoments.length,
        'pendingReveals': pendingReveals,
        'words': words,
        'language': L10n.shared.language.code,
      });
      await HomeWidget.saveWidgetData('seeli.widget.snapshot', snapshot);
      await HomeWidget.saveWidgetData(
        'seeli.language',
        L10n.shared.language.code,
      );
      await HomeWidget.updateWidget(
        androidName: 'TodayWidgetReceiver',
        iOSName: 'TodayWidget',
      );
      await HomeWidget.updateWidget(
        androidName: 'WordsWidgetReceiver',
        iOSName: 'WordsWidget',
      );
    } catch (_) {}
  }

  // --- Auth Actions ---
  Future<void> handleAuthSuccess(AuthResponse res, {bool showWelcome = false}) async {
    await api.setToken(res.token);
    account = res.user;
    _sessionGeneration++;
    isLoggedIn = true;
    welcomePending = showWelcome || res.isNew;
    if (_fcmToken != null) {
      unawaited(api.registerDevice(
        token: _fcmToken!,
        lang: L10n.shared.language.code,
      ));
    }
    if (_pendingDeepLink != null) {
      final link = _pendingDeepLink!;
      _pendingDeepLink = null;
      handleDeepLink(link);
    }
    notifyListeners();
    await refresh();
  }

  Future<void> logout() async {
    if (_fcmToken != null) {
      try {
        await api.unregisterDevice(_fcmToken!);
      } catch (_) {}
    }
    await api.logout();
    await clearSession();
  }

  Future<void> clearSession() async {
    if (_clearingSession) return;
    _clearingSession = true;
    try {
      _sessionGeneration++;
      await api.setToken(null);
      isLoggedIn = false;
      welcomePending = false;
      account = null;
      moments = [];
      friends = [];
      friendPosts = [];
      blocked = [];
      outbox = [];
      activity = [];
      friendRequests = const FriendRequests();
      dailyLimits = null;
      activeDraft = null;
      pendingInvite = null;
      dueSurvey = null;
      openCommentsMomentId = null;
      _pendingDeepLink = null;
      _loadingOnce.clear();
      path.clear();
      if (_outboxDir != null) {
        try {
          if (await _outboxDir!.exists()) {
            await for (final entity in _outboxDir!.list()) {
              if (entity is File) {
                try {
                  await entity.delete();
                } catch (_) {}
              }
            }
          }
        } catch (_) {}
      }
      await NotificationService.cancelAll();
      await forgetOncePhotos(notify: false);
      await _saveCache();
      await updateWidgets();
      notifyListeners();
    } finally {
      _clearingSession = false;
    }
  }

  // --- Drafting & Outbox ---
  void startDraft(Uint8List jpegBytes) {
    activeDraft = Draft(
      imageData: jpegBytes,
      capturedAt: DateTime.now().toUtc(),
      audience: defaultAudience,
    );
  }

  Future<void> commitDraft() async {
    final draft = activeDraft;
    if (draft == null || draft.imageData == null) return;
    await _ensureDirs();
    final id = 'local-${DateTime.now().millisecondsSinceEpoch}';
    final compressed = PhotoPrep.jpeg(draft.imageData!);
    final file = File('${_outboxDir!.path}/$id.jpg');
    await file.writeAsBytes(compressed, flush: true);

    final pending = PendingUpload(
      id: id,
      note: draft.note.trim(),
      placeName: draft.recordPlace ? draft.placeName : null,
      audience: draft.audience,
      createdAt: draft.capturedAt,
      demo: demoMode && serverAllowsDemo,
      recipients: draft.recipients.isEmpty ? null : draft.recipients,
      futureNote: draft.futureNote.trim().isEmpty ? null : draft.futureNote.trim(),
    );
    outbox.insert(0, pending);
    activeDraft = null;
    await _saveCache();
    notifyListeners();
    unawaited(flushOutbox());
  }

  Future<void> flushOutbox() async {
    if (_flushingOutbox || !isLoggedIn || outbox.isEmpty) return;
    _flushingOutbox = true;
    final gen = _sessionGeneration;
    try {
      await _ensureDirs();
      var pruned = false;
      final copy = List<PendingUpload>.from(outbox);
      for (final item in copy) {
        if (gen != _sessionGeneration || !isLoggedIn) break;
        final file = File('${_outboxDir!.path}/${item.id}.jpg');
        if (!await file.exists()) {
          outbox.removeWhere((e) => e.id == item.id);
          pruned = true;
          continue;
        }
        try {
          final bytes = await file.readAsBytes();
          final uploaded = await api.uploadMoment(
            jpegData: bytes,
            note: item.note,
            placeName: item.placeName,
            audience: item.audience,
            recipients: item.recipients,
            createdAt: item.createdAt,
            demo: item.demo,
            futureNote: item.futureNote,
          );
          if (gen != _sessionGeneration || !isLoggedIn) break;
          moments.insert(0, uploaded);
          outbox.removeWhere((e) => e.id == item.id);
          try {
            await file.delete();
          } catch (_) {}
          await _saveCache();
          _scheduleReunions();
          notifyListeners();
        } catch (_) {
          // Stop flushing on network failure; will retry later
          break;
        }
      }
      if (pruned && gen == _sessionGeneration) {
        await _saveCache();
        notifyListeners();
      }
    } finally {
      _flushingOutbox = false;
    }
  }

  // --- Once-Only Viewing ---
  Future<void> viewOncePost(FriendPost post) async {
    if (onceImages.containsKey(post.id) || _loadingOnce.contains(post.id)) {
      return;
    }
    _loadingOnce.add(post.id);
    try {
      final res = await api.viewMoment(post.id);
      if (res.photoUrl != null) {
        final bytes = await api.fetchBytes(res.photoUrl!, noStore: true);
        onceImages[post.id] = bytes;
      }
      if (res.liveUrl != null) {
        final liveBytes = await api.fetchBytes(res.liveUrl!, noStore: true);
        final tmpDir = await getTemporaryDirectory();
        final movFile = File('${tmpDir.path}/once-${post.id}.mov');
        await movFile.writeAsBytes(liveBytes, flush: true);
        onceLiveFiles[post.id] = movFile.path;
      }
      final idx = friendPosts.indexWhere((p) => p.id == post.id);
      if (idx != -1) {
        friendPosts[idx] = friendPosts[idx].copyWith(viewedAt: res.viewedAt);
      }
      notifyListeners();
    } catch (_) {
    } finally {
      _loadingOnce.remove(post.id);
    }
  }

  Future<void> forgetOncePhotos({bool notify = true}) async {
    final hadAny = onceImages.isNotEmpty || onceLiveFiles.isNotEmpty;
    onceImages.clear();
    final paths = onceLiveFiles.values.toList();
    onceLiveFiles.clear();
    for (final path in paths) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    if (notify && hadAny) {
      notifyListeners();
    }
  }

  // --- Deep Links ---
  void handleDeepLink(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'seeli') return;
    if (!initialized || !isLoggedIn) {
      _pendingDeepLink = raw;
      return;
    }

    switch (uri.host) {
      case 'camera':
        navigateTo([const CameraRoute()]);
      case 'memories':
        navigateTo([const MemoriesRoute()]);
      case 'connect':
        navigateTo([const ConnectRoute()]);
      case 'requests':
        navigateTo([const ConnectRoute(), const RequestsRoute()]);
      case 'reunion':
        final due = dueMoments;
        if (due.isNotEmpty) {
          navigateTo([ReunionRoute(due.first.id)]);
        } else {
          navigateTo([const MemoriesRoute()]);
        }
      case 'friend':
        final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
        if (id != null && id.isNotEmpty) {
          navigateTo([
            const ProfileRoute(),
            const FriendsRoute(),
            FriendProfileRoute(id),
          ]);
        }
      case 'comments':
        final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
        if (id != null && id.isNotEmpty) {
          openCommentsMomentId = id;
          commentsVersion++;
          notifyListeners();
        }
      case 'add':
        final invite = FriendInvite.parse(raw);
        if (invite != null) {
          pendingInvite = invite;
          notifyListeners();
        }
      case 'home':
      default:
        popToRoot();
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}
