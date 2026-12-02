import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? code;

  const ApiException(this.statusCode, this.message, {this.code});

  @override
  String toString() => message;
}

class AuthResponse {
  final String token;
  final UserAccount user;
  final bool isNew;

  const AuthResponse({
    required this.token,
    required this.user,
    this.isNew = false,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
        token: json['token'] as String,
        user: UserAccount.fromJson(json['user'] as Map<String, dynamic>),
        isNew: json['isNew'] as bool? ?? false,
      );
}

class AddFriendResponse {
  final String status; // "added" | "requested" | "pending"
  final Friend? friend;

  const AddFriendResponse({required this.status, this.friend});

  factory AddFriendResponse.fromJson(Map<String, dynamic> json) =>
      AddFriendResponse(
        status: json['status'] as String? ?? 'added',
        friend: json['friend'] != null
            ? Friend.fromJson(json['friend'] as Map<String, dynamic>)
            : null,
      );
}

class InvitePreview {
  final PublicUser user;
  final String status; // "none" | "friend" | "incoming" | "outgoing" | "self"

  const InvitePreview({required this.user, required this.status});

  factory InvitePreview.fromJson(Map<String, dynamic> json) => InvitePreview(
        user: PublicUser.fromJson(json['user'] as Map<String, dynamic>),
        status: json['status'] as String? ?? 'none',
      );
}

class ViewResponse {
  final String? photoUrl;
  final String? liveUrl;
  final DateTime viewedAt;

  const ViewResponse({
    this.photoUrl,
    this.liveUrl,
    required this.viewedAt,
  });

  factory ViewResponse.fromJson(Map<String, dynamic> json) => ViewResponse(
        photoUrl: json['photoUrl'] as String?,
        liveUrl: json['liveUrl'] as String?,
        viewedAt: DateTime.parse(json['viewedAt'] as String).toUtc(),
      );
}

class HealthResponse {
  final bool allowDemo;
  const HealthResponse({this.allowDemo = false});

  factory HealthResponse.fromJson(Map<String, dynamic> json) =>
      HealthResponse(allowDemo: json['allowDemo'] as bool? ?? false);
}

class ApiClient {
  static final ApiClient shared = ApiClient._();
  ApiClient._();

  static const defaultBaseUrl = 'https://api.seeli.cam';
  static const _urlKey = 'seeli.apiURL';
  static const _tokenKey = 'seeli.token';

  final _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final http.Client _client = http.Client();

  String _baseUrl = defaultBaseUrl;
  String? _token;
  void Function()? onUnauthorized;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_urlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = _normalizeUrl(savedUrl);
    }
    try {
      _token = await _secureStorage.read(key: _tokenKey);
    } catch (_) {
      _token = prefs.getString(_tokenKey);
    }
  }

  Future<void> setBaseUrl(String url) async {
    final normalized =
        url.trim().isEmpty ? defaultBaseUrl : _normalizeUrl(url.trim());
    _baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    if (normalized == defaultBaseUrl) {
      await prefs.remove(_urlKey);
    } else {
      await prefs.setString(_urlKey, normalized);
    }
  }

  Future<void> setToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    try {
      if (token == null || token.isEmpty) {
        await _secureStorage.delete(key: _tokenKey);
      } else {
        await _secureStorage.write(key: _tokenKey, value: token);
      }
    } catch (_) {
      if (token == null || token.isEmpty) {
        await prefs.remove(_tokenKey);
      } else {
        await prefs.setString(_tokenKey, token);
      }
    }
  }

  String _normalizeUrl(String raw) =>
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;

  Uri _uri(String path) {
    final p = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse('$_baseUrl/v1/$p');
  }

  Map<String, String> _headers({bool jsonBody = false}) => {
        'Accept': 'application/json',
        if (jsonBody) 'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
    bool allowUnauthorizedCallback = true,
  }) async {
    final uri = _uri(path);
    final req = http.Request(method, uri);
    req.headers.addAll(_headers(jsonBody: body != null));
    if (body != null) {
      req.body = jsonEncode(body);
    }

    final res = await _client
        .send(req)
        .then(http.Response.fromStream)
        .timeout(timeout);

    if (res.statusCode == 401) {
      if (allowUnauthorizedCallback) {
        onUnauthorized?.call();
      }
      throw const ApiException(401, 'Unauthorized', code: 'unauthorized');
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      String msg = 'HTTP ${res.statusCode}';
      String? code;
      try {
        final err = jsonDecode(res.body);
        if (err is Map<String, dynamic>) {
          msg = (err['error'] ?? err['message'] ?? msg).toString();
          code = err['code']?.toString();
        }
      } catch (_) {}
      throw ApiException(res.statusCode, msg, code: code);
    }

    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<Uint8List> fetchBytes(String url, {bool noStore = true}) async {
    final resolved = url.startsWith('http')
        ? url
        : '$_baseUrl${url.startsWith('/') ? '' : '/'}$url';
    final res = await _client.get(
      Uri.parse(resolved),
      headers: {
        if (noStore) 'Cache-Control': 'no-store',
      },
    ).timeout(const Duration(seconds: 30));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, 'Failed to load media');
    }
    return res.bodyBytes;
  }

  // --- Health & Limits ---
  Future<HealthResponse> health() async {
    final data = await _request('GET', 'health',
        allowUnauthorizedCallback: false) as Map<String, dynamic>;
    return HealthResponse.fromJson(data);
  }

  Future<DailyLimits> limits() async {
    final data = await _request('GET', 'limits') as Map<String, dynamic>;
    return DailyLimits.fromJson(data);
  }

  // --- Auth ---
  Future<AuthResponse> signUp({
    required String name,
    required String handle,
    required String email,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      'auth/signup',
      body: {
        'name': name,
        'handle': handle,
        'email': email,
        'password': password,
      },
      allowUnauthorizedCallback: false,
    ) as Map<String, dynamic>;
    return AuthResponse.fromJson(data);
  }

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      'auth/login',
      body: {'email': email, 'password': password},
      allowUnauthorizedCallback: false,
    ) as Map<String, dynamic>;
    return AuthResponse.fromJson(data);
  }

  Future<AuthResponse> signInWithProvider({
    required String provider, // "google" | "apple"
    required String idToken,
    required String nonce,
    String? name,
    String? authorizationCode,
  }) async {
    final data = await _request(
      'POST',
      'auth/$provider',
      body: {
        'idToken': idToken,
        'nonce': nonce,
        if (name != null && name.isNotEmpty) 'name': name,
        if (authorizationCode != null) 'authorizationCode': authorizationCode,
      },
      allowUnauthorizedCallback: false,
    ) as Map<String, dynamic>;
    return AuthResponse.fromJson(data);
  }

  Future<void> logout() async {
    try {
      await _request('POST', 'auth/logout', allowUnauthorizedCallback: false);
    } catch (_) {}
  }

  // --- Account ---
  Future<UserAccount> me() async {
    final data = await _request('GET', 'me') as Map<String, dynamic>;
    return UserAccount.fromJson(data);
  }

  Future<UserAccount> updateMe({
    required String name,
    required String bio,
    String? handle,
  }) async {
    final data = await _request(
      'PATCH',
      'me',
      body: {
        'name': name,
        'bio': bio,
        if (handle != null) 'handle': handle,
      },
    ) as Map<String, dynamic>;
    return UserAccount.fromJson(data);
  }

  Future<void> deleteMe({String? appleAuthorizationCode}) async {
    await _request(
      'DELETE',
      'me',
      body: appleAuthorizationCode != null
          ? {'appleAuthorizationCode': appleAuthorizationCode}
          : null,
    );
  }

  Future<UserAccount> rotateInvite() async {
    final data = await _request('POST', 'me/invite/rotate') as Map<String, dynamic>;
    return UserAccount.fromJson(data);
  }

  Future<void> registerDevice({
    required String token,
    required String lang,
  }) async {
    await _request(
      'PUT',
      'me/device',
      body: {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
        if (Platform.isIOS) 'env': const bool.fromEnvironment('dart.vm.product') ? 'production' : 'sandbox',
        'lang': lang,
      },
    );
  }

  Future<void> unregisterDevice(String token) async {
    await _request(
      'DELETE',
      'me/device',
      body: {'token': token},
      allowUnauthorizedCallback: false,
    );
  }

  // --- Moments ---
  Future<List<Moment>> moments() async {
    final data = await _request('GET', 'moments') as List<dynamic>;
    return data
        .map((e) => Moment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Moment> uploadMoment({
    required Uint8List jpegData,
    Uint8List? liveMovData,
    required String note,
    String? placeName,
    required Audience audience,
    List<String>? recipients,
    required DateTime createdAt,
    required bool demo,
    String? futureNote,
  }) async {
    final req = http.MultipartRequest('POST', _uri('moments'));
    req.headers.addAll(_headers());
    req.fields['note'] = note;
    if (placeName != null && placeName.isNotEmpty) {
      req.fields['placeName'] = placeName;
    }
    req.fields['audience'] = audience.raw;
    if (recipients != null && recipients.isNotEmpty) {
      req.fields['recipients'] = jsonEncode(recipients);
    }
    req.fields['createdAt'] = createdAt.toUtc().toIso8601String();
    req.fields['demo'] = demo.toString();
    if (futureNote != null && futureNote.isNotEmpty) {
      req.fields['futureNote'] = futureNote;
    }
    req.files.add(
      http.MultipartFile.fromBytes(
        'photo',
        jpegData,
        filename: 'photo.jpg',
      ),
    );
    if (liveMovData != null) {
      req.files.add(
        http.MultipartFile.fromBytes(
          'live',
          liveMovData,
          filename: 'live.mov',
        ),
      );
    }

    final res = await _client
        .send(req)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 120));
    if (res.statusCode == 401) {
      onUnauthorized?.call();
      throw const ApiException(401, 'Unauthorized', code: 'unauthorized');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String msg = 'HTTP ${res.statusCode}';
      try {
        final err = jsonDecode(res.body);
        if (err is Map<String, dynamic>) {
          msg = (err['error'] ?? err['message'] ?? msg).toString();
        }
      } catch (_) {}
      throw ApiException(res.statusCode, msg);
    }
    return Moment.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<Moment> reuniteMoment(String id) async {
    final data =
        await _request('POST', 'moments/$id/reunite') as Map<String, dynamic>;
    return Moment.fromJson(data);
  }

  Future<Moment> updateReflection(String id, String reflection) async {
    final data = await _request(
      'PATCH',
      'moments/$id',
      body: {'reflection': reflection},
    ) as Map<String, dynamic>;
    return Moment.fromJson(data);
  }

  Future<void> deleteMoment(String id) async {
    await _request('DELETE', 'moments/$id');
  }

  Future<ViewResponse> viewMoment(String id) async {
    final data =
        await _request('POST', 'moments/$id/view') as Map<String, dynamic>;
    return ViewResponse.fromJson(data);
  }

  // --- Comments ---
  Future<CommentThread> commentThread(String momentId) async {
    final data = await _request('GET', 'moments/$momentId/comments?v=2')
        as Map<String, dynamic>;
    return CommentThread.fromJson(data);
  }

  Future<ThreadComment> postComment({
    required String momentId,
    required String text,
    required String visibility,
    String? parentId,
  }) async {
    final data = await _request(
      'POST',
      'moments/$momentId/comments',
      body: {
        'text': text,
        'visibility': visibility,
        if (parentId != null) 'parentId': parentId,
      },
    ) as Map<String, dynamic>;
    return ThreadComment.fromJson(data);
  }

  Future<ThreadComment> editComment({
    required String momentId,
    required String commentId,
    required String text,
  }) async {
    final data = await _request(
      'PATCH',
      'moments/$momentId/comments/$commentId',
      body: {'text': text},
    ) as Map<String, dynamic>;
    return ThreadComment.fromJson(data);
  }

  Future<void> deleteComment({
    required String momentId,
    required String commentId,
  }) async {
    await _request('DELETE', 'moments/$momentId/comments/$commentId');
  }

  Future<void> approveComment({
    required String momentId,
    required String commentId,
    required bool approve,
  }) async {
    await _request(
      'POST',
      'moments/$momentId/comments/$commentId/approve',
      body: {'approve': approve},
    );
  }

  // --- Feed & Activity ---
  Future<List<FriendPost>> feed() async {
    final data = await _request('GET', 'feed') as List<dynamic>;
    return data
        .map((e) => FriendPost.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ActivityFeed> activity({int sinceEpochMs = 0}) async {
    final data = await _request('GET', 'activity?v=2&since=$sinceEpochMs')
        as Map<String, dynamic>;
    return ActivityFeed.fromJson(data);
  }

  // --- Friends, Invites & Safety ---
  Future<InvitePreview> previewInvite(String code) async {
    final data = await _request('GET', 'invites/${Uri.encodeComponent(code)}')
        as Map<String, dynamic>;
    return InvitePreview.fromJson(data);
  }

  Future<List<Friend>> friends() async {
    final data = await _request('GET', 'friends') as List<dynamic>;
    return data
        .map((e) => Friend.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AddFriendResponse> addFriend(String code) async {
    final data = await _request(
      'POST',
      'friends',
      body: {'code': code, 'request': true},
    ) as Map<String, dynamic>;
    return AddFriendResponse.fromJson(data);
  }

  Future<Friend> updateFriend(
    String id, {
    bool? close,
    bool? muted,
    String? memo,
  }) async {
    final data = await _request(
      'PATCH',
      'friends/$id',
      body: {
        if (close != null) 'close': close,
        if (muted != null) 'muted': muted,
        if (memo != null) 'memo': memo,
      },
    ) as Map<String, dynamic>;
    return Friend.fromJson(data);
  }

  Future<void> removeFriend(String id) async {
    await _request('DELETE', 'friends/$id');
  }

  Future<void> blockFriend(String id) async {
    await _request('POST', 'friends/$id/block');
  }

  Future<FriendRequests> friendRequests() async {
    final data =
        await _request('GET', 'friend-requests') as Map<String, dynamic>;
    return FriendRequests.fromJson(data);
  }

  Future<Friend> acceptFriendRequest(String userId) async {
    final data = await _request('POST', 'friend-requests/$userId/accept')
        as Map<String, dynamic>;
    return Friend.fromJson(data);
  }

  Future<void> declineOrCancelFriendRequest(String userId) async {
    await _request('DELETE', 'friend-requests/$userId');
  }

  Future<List<PublicUser>> blocks() async {
    final data = await _request('GET', 'blocks') as List<dynamic>;
    return data
        .map((e) => PublicUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> unblock(String id) async {
    await _request('DELETE', 'blocks/$id');
  }

  Future<void> reportUser(String userId) async {
    await _request(
      'POST',
      'reports',
      body: {'userId': userId, 'reason': 'user_report'},
    );
  }

  // --- Surveys ---
  Future<SurveyDue?> dueSurvey() async {
    final data = await _request('GET', 'survey/due');
    if (data == null || data is! Map<String, dynamic>) return null;
    if (data['milestone'] == null) return null;
    return SurveyDue.fromJson(data);
  }

  Future<void> submitSurvey(int milestone, Map<String, dynamic> answers) async {
    await _request(
      'POST',
      'survey/$milestone',
      body: {'answers': answers},
    );
  }
}
