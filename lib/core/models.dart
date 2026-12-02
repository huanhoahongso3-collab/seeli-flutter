import 'dart:typed_data';

enum Audience {
  onlyMe('onlyMe', 'ONLY ME', 'audience.onlyMe.desc'),
  closeFriends('closeFriends', 'CLOSE FRIENDS', 'audience.close.desc'),
  selected('selected', 'CHOSEN', 'audience.selected.desc'),
  circle('circle', 'MY CIRCLE', 'audience.circle.desc'),
  everyone('everyone', 'PUBLIC', 'audience.public.desc');

  const Audience(this.raw, this.badge, this.descriptionKey);
  final String raw;
  final String badge;
  final String descriptionKey;

  static Audience fromRaw(String? raw) {
    if (raw == null) return Audience.circle;
    for (final a in Audience.values) {
      if (a.raw == raw) return a;
    }
    return Audience.circle;
  }
}

class ShareInfo {
  final Audience audience;
  final List<String> recipientIds;

  const ShareInfo({
    required this.audience,
    this.recipientIds = const [],
  });

  factory ShareInfo.fromJson(Map<String, dynamic> json) => ShareInfo(
        audience: Audience.fromRaw(json['audience'] as String?),
        recipientIds: (json['recipientIds'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );

  Map<String, dynamic> toJson() => {
        'audience': audience.raw,
        'recipientIds': recipientIds,
      };
}

String _initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}

DateTime _parseDate(dynamic v) => DateTime.parse(v as String).toUtc();
DateTime? _parseDateOpt(dynamic v) =>
    v == null ? null : DateTime.parse(v as String).toUtc();

String _isoDate(DateTime d) {
  final u = d.toUtc();
  final truncated =
      DateTime.utc(u.year, u.month, u.day, u.hour, u.minute, u.second);
  return truncated.toIso8601String();
}

class PublicUser {
  final String id;
  final String name;
  final String handle;

  const PublicUser({
    required this.id,
    required this.name,
    required this.handle,
  });

  String get initial => _initialOf(name);

  factory PublicUser.fromJson(Map<String, dynamic> json) => PublicUser(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        handle: json['handle'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'handle': handle,
      };
}

class Comment {
  final String id;
  final String text;
  final DateTime createdAt;
  final PublicUser author;
  final String? reply;
  final DateTime? repliedAt;

  const Comment({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.author,
    this.reply,
    this.repliedAt,
  });

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
        id: json['id'] as String,
        text: json['text'] as String? ?? '',
        createdAt: _parseDate(json['createdAt']),
        author: PublicUser.fromJson(json['author'] as Map<String, dynamic>),
        reply: json['reply'] as String?,
        repliedAt: _parseDateOpt(json['repliedAt']),
      );
}

class ActivityItem {
  final String type;
  final String? momentId;
  final DateTime at;
  final PublicUser user;
  final String? commentId;
  final String? text;
  final bool? pending;

  const ActivityItem({
    required this.type,
    this.momentId,
    required this.at,
    required this.user,
    this.commentId,
    this.text,
    this.pending,
  });

  String get key =>
      '$type-${commentId ?? momentId ?? ""}-${user.id}-${at.millisecondsSinceEpoch ~/ 1000}';

  factory ActivityItem.fromJson(Map<String, dynamic> json) => ActivityItem(
        type: json['type'] as String,
        momentId: json['momentId'] as String?,
        at: _parseDate(json['at']),
        user: PublicUser.fromJson(json['user'] as Map<String, dynamic>),
        commentId: json['commentId'] as String?,
        text: json['text'] as String?,
        pending: json['pending'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        if (momentId != null) 'momentId': momentId,
        'at': _isoDate(at),
        'user': user.toJson(),
        if (commentId != null) 'commentId': commentId,
        if (text != null) 'text': text,
        if (pending != null) 'pending': pending,
      };
}

class ThreadComment {
  final String id;
  final String? parentId;
  final String text;
  final DateTime createdAt;
  final DateTime? editedAt;
  final PublicUser author;
  final String visibility; // "owner" | "circle"
  final String status; // "pending" | "approved" | "rejected"
  final bool mine;

  const ThreadComment({
    required this.id,
    this.parentId,
    required this.text,
    required this.createdAt,
    this.editedAt,
    required this.author,
    this.visibility = 'owner',
    this.status = 'approved',
    this.mine = false,
  });

  bool get isPending => visibility == 'circle' && status == 'pending';

  factory ThreadComment.fromJson(Map<String, dynamic> json) => ThreadComment(
        id: json['id'] as String,
        parentId: json['parentId'] as String?,
        text: json['text'] as String? ?? '',
        createdAt: _parseDate(json['createdAt']),
        editedAt: _parseDateOpt(json['editedAt']),
        author: PublicUser.fromJson(json['author'] as Map<String, dynamic>),
        visibility: json['visibility'] as String? ?? 'owner',
        status: json['status'] as String? ?? 'approved',
        mine: json['mine'] as bool? ?? false,
      );
}

class CommentThread {
  final bool isOwner;
  final List<ThreadComment> comments;

  const CommentThread({required this.isOwner, required this.comments});

  factory CommentThread.fromJson(Map<String, dynamic> json) => CommentThread(
        isOwner: json['isOwner'] as bool? ?? false,
        comments: (json['comments'] as List<dynamic>? ?? [])
            .map((e) => ThreadComment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class FriendRequest {
  final PublicUser user;
  final DateTime createdAt;

  const FriendRequest({required this.user, required this.createdAt});

  factory FriendRequest.fromJson(Map<String, dynamic> json) => FriendRequest(
        user: PublicUser.fromJson(json['user'] as Map<String, dynamic>),
        createdAt: _parseDate(json['createdAt']),
      );

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'createdAt': _isoDate(createdAt),
      };
}

class FriendRequests {
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;

  const FriendRequests({
    this.incoming = const [],
    this.outgoing = const [],
  });

  factory FriendRequests.fromJson(Map<String, dynamic> json) => FriendRequests(
        incoming: (json['incoming'] as List<dynamic>? ?? [])
            .map((e) => FriendRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
        outgoing: (json['outgoing'] as List<dynamic>? ?? [])
            .map((e) => FriendRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'incoming': incoming.map((e) => e.toJson()).toList(),
        'outgoing': outgoing.map((e) => e.toJson()).toList(),
      };
}

class ActivityFeed {
  final DateTime now;
  final List<ActivityItem> items;

  const ActivityFeed({required this.now, required this.items});

  factory ActivityFeed.fromJson(Map<String, dynamic> json) => ActivityFeed(
        now: _parseDate(json['now']),
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => ActivityItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CommentReply {
  final String reply;
  final DateTime repliedAt;

  const CommentReply({required this.reply, required this.repliedAt});

  factory CommentReply.fromJson(Map<String, dynamic> json) => CommentReply(
        reply: json['reply'] as String? ?? '',
        repliedAt: _parseDate(json['repliedAt']),
      );
}

class Moment {
  final String id;
  final String note;
  final String? placeName;
  final Audience audience;
  final DateTime createdAt;
  final DateTime revealAt;
  final DateTime? reunitedAt;
  final String? reflection;
  final int commentCount;
  final String? photoUrl;
  final bool? isPending;
  final ShareInfo? share;
  final int? pendingCount;
  final DateTime? lastCommentAt;
  final String? futureNote;
  final bool? hasLive;
  final String? liveUrl;

  const Moment({
    required this.id,
    required this.note,
    this.placeName,
    this.audience = Audience.onlyMe,
    required this.createdAt,
    required this.revealAt,
    this.reunitedAt,
    this.reflection,
    this.commentCount = 0,
    this.photoUrl,
    this.isPending,
    this.share,
    this.pendingCount,
    this.lastCommentAt,
    this.futureNote,
    this.hasLive,
    this.liveUrl,
  });

  bool get isRevealed => reunitedAt != null;
  Audience get sharedWith => share?.audience ?? audience;

  factory Moment.fromJson(Map<String, dynamic> json) => Moment(
        id: json['id'] as String,
        note: json['note'] as String? ?? '',
        placeName: json['placeName'] as String?,
        audience: Audience.fromRaw(json['audience'] as String?),
        createdAt: _parseDate(json['createdAt']),
        revealAt: _parseDate(json['revealAt']),
        reunitedAt: _parseDateOpt(json['reunitedAt']),
        reflection: json['reflection'] as String?,
        commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
        photoUrl: json['photoUrl'] as String?,
        isPending: json['isPending'] as bool?,
        share: json['share'] != null
            ? ShareInfo.fromJson(json['share'] as Map<String, dynamic>)
            : null,
        pendingCount: (json['pendingCount'] as num?)?.toInt(),
        lastCommentAt: _parseDateOpt(json['lastCommentAt']),
        futureNote: json['futureNote'] as String?,
        hasLive: json['hasLive'] as bool?,
        liveUrl: json['liveUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'note': note,
        if (placeName != null) 'placeName': placeName,
        'audience': audience.raw,
        'createdAt': _isoDate(createdAt),
        'revealAt': _isoDate(revealAt),
        if (reunitedAt != null) 'reunitedAt': _isoDate(reunitedAt!),
        if (reflection != null) 'reflection': reflection,
        'commentCount': commentCount,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (isPending != null) 'isPending': isPending,
        if (share != null) 'share': share!.toJson(),
        if (pendingCount != null) 'pendingCount': pendingCount,
        if (lastCommentAt != null) 'lastCommentAt': _isoDate(lastCommentAt!),
        if (futureNote != null) 'futureNote': futureNote,
        if (hasLive != null) 'hasLive': hasLive,
        if (liveUrl != null) 'liveUrl': liveUrl,
      };
}

class Friend {
  final String id;
  final String name;
  final String handle;
  final String bio;
  final String memo;
  final DateTime connectedAt;
  final bool? close;
  final bool? muted;

  const Friend({
    required this.id,
    required this.name,
    required this.handle,
    this.bio = '',
    this.memo = '',
    required this.connectedAt,
    this.close = false,
    this.muted = false,
  });

  bool get isClose => close == true;
  bool get isMuted => muted == true;
  String get initial => _initialOf(name);

  factory Friend.fromJson(Map<String, dynamic> json) => Friend(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        handle: json['handle'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
        memo: json['memo'] as String? ?? '',
        connectedAt: _parseDate(json['connectedAt']),
        close: json['close'] as bool?,
        muted: json['muted'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'handle': handle,
        'bio': bio,
        'memo': memo,
        'connectedAt': _isoDate(connectedAt),
        if (close != null) 'close': close,
        if (muted != null) 'muted': muted,
      };
}

class FriendPost {
  final String id;
  final PublicUser author;
  final String note;
  final DateTime createdAt;
  final bool revealed;
  final String? photoUrl;
  final String? myComment;
  final String? myCommentReply;
  final DateTime? myCommentRepliedAt;
  final int scene;
  final DateTime? viewedAt;
  final int? commentCount;
  final int? myCommentCount;
  final int? repliesToMe;
  final DateTime? lastActivityAt;
  final Audience? shareAudience;
  final bool? hasLive;

  const FriendPost({
    required this.id,
    required this.author,
    required this.note,
    required this.createdAt,
    this.revealed = false,
    this.photoUrl,
    this.myComment,
    this.myCommentReply,
    this.myCommentRepliedAt,
    this.scene = 0,
    this.viewedAt,
    this.commentCount,
    this.myCommentCount,
    this.repliesToMe,
    this.lastActivityAt,
    this.shareAudience,
    this.hasLive,
  });

  bool get hasMyActivity =>
      (myCommentCount ?? 0) > 0 || (repliesToMe ?? 0) > 0 || myComment != null;

  FriendPost copyWith({
    DateTime? viewedAt,
    int? commentCount,
    int? myCommentCount,
    String? myComment,
  }) =>
      FriendPost(
        id: id,
        author: author,
        note: note,
        createdAt: createdAt,
        revealed: revealed,
        photoUrl: photoUrl,
        myComment: myComment ?? this.myComment,
        myCommentReply: myCommentReply,
        myCommentRepliedAt: myCommentRepliedAt,
        scene: scene,
        viewedAt: viewedAt ?? this.viewedAt,
        commentCount: commentCount ?? this.commentCount,
        myCommentCount: myCommentCount ?? this.myCommentCount,
        repliesToMe: repliesToMe,
        lastActivityAt: lastActivityAt,
        shareAudience: shareAudience,
        hasLive: hasLive,
      );

  factory FriendPost.fromJson(Map<String, dynamic> json) => FriendPost(
        id: json['id'] as String,
        author: PublicUser.fromJson(json['author'] as Map<String, dynamic>),
        note: json['note'] as String? ?? '',
        createdAt: _parseDate(json['createdAt']),
        revealed: json['revealed'] as bool? ?? false,
        photoUrl: json['photoUrl'] as String?,
        myComment: json['myComment'] as String?,
        myCommentReply: json['myCommentReply'] as String?,
        myCommentRepliedAt: _parseDateOpt(json['myCommentRepliedAt']),
        scene: (json['scene'] as num?)?.toInt() ?? 0,
        viewedAt: _parseDateOpt(json['viewedAt']),
        commentCount: (json['commentCount'] as num?)?.toInt(),
        myCommentCount: (json['myCommentCount'] as num?)?.toInt(),
        repliesToMe: (json['repliesToMe'] as num?)?.toInt(),
        lastActivityAt: _parseDateOpt(json['lastActivityAt']),
        shareAudience: json['shareAudience'] != null
            ? Audience.fromRaw(json['shareAudience'] as String?)
            : null,
        hasLive: json['hasLive'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author.toJson(),
        'note': note,
        'createdAt': _isoDate(createdAt),
        'revealed': revealed,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (myComment != null) 'myComment': myComment,
        if (myCommentReply != null) 'myCommentReply': myCommentReply,
        if (myCommentRepliedAt != null)
          'myCommentRepliedAt': _isoDate(myCommentRepliedAt!),
        'scene': scene,
        if (viewedAt != null) 'viewedAt': _isoDate(viewedAt!),
        if (commentCount != null) 'commentCount': commentCount,
        if (myCommentCount != null) 'myCommentCount': myCommentCount,
        if (repliesToMe != null) 'repliesToMe': repliesToMe,
        if (lastActivityAt != null)
          'lastActivityAt': _isoDate(lastActivityAt!),
        if (shareAudience != null) 'shareAudience': shareAudience!.raw,
        if (hasLive != null) 'hasLive': hasLive,
      };
}

class UserAccount {
  final String id;
  final String name;
  final String handle;
  final String email;
  final String bio;
  final String inviteCode;
  final bool? hasPassword;
  final List<String>? providers;

  const UserAccount({
    required this.id,
    required this.name,
    required this.handle,
    required this.email,
    this.bio = '',
    this.inviteCode = '',
    this.hasPassword = true,
    this.providers = const [],
  });

  String get initial => _initialOf(name);

  factory UserAccount.fromJson(Map<String, dynamic> json) => UserAccount(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        handle: json['handle'] as String? ?? '',
        email: json['email'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
        inviteCode: json['inviteCode'] as String? ?? '',
        hasPassword: json['hasPassword'] as bool?,
        providers: (json['providers'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'handle': handle,
        'email': email,
        'bio': bio,
        'inviteCode': inviteCode,
        if (hasPassword != null) 'hasPassword': hasPassword,
        if (providers != null) 'providers': providers,
      };
}

class Draft {
  Uint8List? imageData;
  DateTime capturedAt;
  String note;
  bool recordPlace;
  String? placeName;
  Audience audience;
  List<String> recipients;
  String futureNote;

  Draft({
    this.imageData,
    DateTime? capturedAt,
    this.note = '',
    this.recordPlace = true,
    this.placeName,
    this.audience = Audience.onlyMe,
    this.recipients = const [],
    this.futureNote = '',
  }) : capturedAt = capturedAt ?? DateTime.now().toUtc();
}

class PendingUpload {
  final String id;
  final String note;
  final String? placeName;
  final Audience audience;
  final DateTime createdAt;
  final bool demo;
  final List<String>? recipients;
  final String? futureNote;

  const PendingUpload({
    required this.id,
    required this.note,
    this.placeName,
    required this.audience,
    required this.createdAt,
    required this.demo,
    this.recipients,
    this.futureNote,
  });

  factory PendingUpload.fromJson(Map<String, dynamic> json) => PendingUpload(
        id: json['id'] as String,
        note: json['note'] as String? ?? '',
        placeName: json['placeName'] as String?,
        audience: Audience.fromRaw(json['audience'] as String?),
        createdAt: _parseDate(json['createdAt']),
        demo: json['demo'] as bool? ?? false,
        recipients: (json['recipients'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
        futureNote: json['futureNote'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'note': note,
        if (placeName != null) 'placeName': placeName,
        'audience': audience.raw,
        'createdAt': _isoDate(createdAt),
        'demo': demo,
        if (recipients != null) 'recipients': recipients,
        if (futureNote != null) 'futureNote': futureNote,
      };
}

class DailyLimits {
  final Quota shared;
  final Quota priv;
  final String? donateUrl;

  const DailyLimits({
    required this.shared,
    required this.priv,
    this.donateUrl,
  });

  factory DailyLimits.fromJson(Map<String, dynamic> json) => DailyLimits(
        shared: Quota.fromJson(json['shared'] as Map<String, dynamic>),
        priv: Quota.fromJson(json['private'] as Map<String, dynamic>),
        donateUrl: json['donateUrl'] as String?,
      );
}

class Quota {
  final int used;
  final int limit;
  final int remaining;

  const Quota({
    required this.used,
    required this.limit,
    required this.remaining,
  });

  factory Quota.fromJson(Map<String, dynamic> json) => Quota(
        used: (json['used'] as num?)?.toInt() ?? 0,
        limit: (json['limit'] as num?)?.toInt() ?? 0,
        remaining: (json['remaining'] as num?)?.toInt() ?? 0,
      );
}

class SurveyQuestion {
  final String id;
  final String type; // "scale" | "choice" | "multi" | "text"
  final String title;
  final List<String> options;
  final bool required;

  const SurveyQuestion({
    required this.id,
    required this.type,
    required this.title,
    this.options = const [],
    this.required = true,
  });

  factory SurveyQuestion.fromJson(Map<String, dynamic> json) => SurveyQuestion(
        id: json['id'] as String,
        type: json['type'] as String? ?? 'text',
        title: json['title'] as String? ?? '',
        options: (json['options'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        required: json['required'] as bool? ?? true,
      );
}

class SurveyDue {
  final int milestone;
  final List<SurveyQuestion> questions;

  const SurveyDue({required this.milestone, required this.questions});

  factory SurveyDue.fromJson(Map<String, dynamic> json) => SurveyDue(
        milestone: (json['milestone'] as num).toInt(),
        questions: (json['questions'] as List<dynamic>? ?? [])
            .map((e) => SurveyQuestion.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class FriendInvite {
  final String code;
  final String name;

  const FriendInvite({required this.code, required this.name});

  String get url => Uri(
        scheme: 'seeli',
        host: 'add',
        queryParameters: {'c': code, 'n': name},
      ).toString();

  static FriendInvite? parse(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.scheme == 'seeli' && uri.host == 'add') {
      final code = uri.queryParameters['c']?.trim();
      if (code != null && RegExp(r'^[A-Za-z0-9]{4,32}$').hasMatch(code)) {
        return FriendInvite(
          code: code.toUpperCase(),
          name: uri.queryParameters['n'] ?? '',
        );
      }
    }
    final clean = trimmed.toUpperCase().replaceAll(' ', '').replaceAll('-', '');
    if (clean.length != 8 || !RegExp(r'^[A-Z0-9]{8}$').hasMatch(clean)) {
      return null;
    }
    return FriendInvite(code: clean, name: '');
  }
}

sealed class SeeliRoute {
  const SeeliRoute();
  String get routeKey;
}

class CameraRoute extends SeeliRoute {
  const CameraRoute();
  @override
  String get routeKey => 'camera';
}

class PostRoute extends SeeliRoute {
  const PostRoute();
  @override
  String get routeKey => 'post';
}

class AudienceRoute extends SeeliRoute {
  const AudienceRoute();
  @override
  String get routeKey => 'audience';
}

class PostedRoute extends SeeliRoute {
  const PostedRoute();
  @override
  String get routeKey => 'posted';
}

class ConnectRoute extends SeeliRoute {
  const ConnectRoute();
  @override
  String get routeKey => 'connect';
}

class MemoriesRoute extends SeeliRoute {
  const MemoriesRoute();
  @override
  String get routeKey => 'memories';
}

class ProfileRoute extends SeeliRoute {
  const ProfileRoute();
  @override
  String get routeKey => 'profile';
}

class FriendsRoute extends SeeliRoute {
  const FriendsRoute();
  @override
  String get routeKey => 'friends';
}

class FriendProfileRoute extends SeeliRoute {
  final String id;
  const FriendProfileRoute(this.id);
  @override
  String get routeKey => 'friend:$id';
}

class PrivacyRoute extends SeeliRoute {
  const PrivacyRoute();
  @override
  String get routeKey => 'privacy';
}

class SettingsRoute extends SeeliRoute {
  const SettingsRoute();
  @override
  String get routeKey => 'settings';
}

class VerifiedRoute extends SeeliRoute {
  const VerifiedRoute();
  @override
  String get routeKey => 'verified';
}

class RequestsRoute extends SeeliRoute {
  const RequestsRoute();
  @override
  String get routeKey => 'requests';
}

class ScanRoute extends SeeliRoute {
  const ScanRoute();
  @override
  String get routeKey => 'scan';
}

class MyQRRoute extends SeeliRoute {
  const MyQRRoute();
  @override
  String get routeKey => 'myqr';
}

class ReunionRoute extends SeeliRoute {
  final String id;
  const ReunionRoute(this.id);
  @override
  String get routeKey => 'reunion:$id';
}

class MomentDetailRoute extends SeeliRoute {
  final String id;
  const MomentDetailRoute(this.id);
  @override
  String get routeKey => 'detail:$id';
}
