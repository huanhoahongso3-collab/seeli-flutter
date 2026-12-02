import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/app_store.dart';
import '../../core/date_text.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../landscape.dart';
import '../live_photo.dart';
import '../theme.dart';
import 'comment_thread_sheet.dart';
import 'once_photo_viewer.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  bool _showOlder = false;

  @override
  void initState() {
    super.initState();
    AppStore.shared.markConnectSeen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppStore.shared.forgetOncePhotos(notify: false),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);
        final posts = store.friendPosts;
        final incoming = store.friendRequests.incoming;
        final now = store.now;

    final recentActivity = store.activity.where((a) {
      final days = now.difference(a.at).inDays;
      if (a.type == 'friend_added') return days <= 7;
      return days <= 30;
    }).toList();

    final newPosts = posts.where((p) => p.viewedAt == null).toList();
    final activePosts =
        posts.where((p) => p.viewedAt != null && p.hasMyActivity).toList();
    final olderPosts =
        posts.where((p) => p.viewedAt != null && !p.hasMyActivity).toList();

    return SeeliScreen(
      title: l10n('connect.title'),
      onBack: () => store.pop(),
      trailing: IconButton(
        onPressed: () => store.push(const ScanRoute()),
        icon: Icon(Icons.qr_code_scanner_rounded, color: c.ink),
      ),
      scrollable: false,
      padding: EdgeInsets.zero,
      child: RefreshIndicator(
        color: c.green,
        onRefresh: store.refresh,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          children: [
            if (incoming.isNotEmpty) ...[
              SeeliCard(
                color: c.greenPale,
                onTap: () => store.push(const RequestsRoute()),
                child: Row(
                  children: [
                    Icon(Icons.person_add_outlined, color: c.green),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n('connect.requests_banner', [incoming.length]),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.ink),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (recentActivity.isNotEmpty) ...[
              SectionTitle(l10n('connect.activity')),
              ...recentActivity.take(5).map((a) => _ActivityRow(item: a)),
              const SizedBox(height: 8),
            ],
            if (posts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    l10n('connect.empty'),
                    style: SeeliTheme.mincho(context, size: 15, color: c.muted),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            if (newPosts.isNotEmpty) ...[
              SectionTitle(l10n('connect.section.new')),
              ...newPosts.map((p) => _FriendPostCard(post: p)),
            ],
            if (activePosts.isNotEmpty) ...[
              SectionTitle(l10n('connect.section.active')),
              ...activePosts.map((p) => _FriendPostCard(post: p)),
            ],
            if (olderPosts.isNotEmpty) ...[
              InkWell(
                onTap: () => setState(() => _showOlder = !_showOlder),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      SectionTitle(l10n('connect.section.older')),
                      const Spacer(),
                      Icon(
                        _showOlder
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: c.muted,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showOlder) ...olderPosts.map((p) => _FriendPostCard(post: p)),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
      },
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final ActivityItem item;
  const _ActivityRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    final label = switch (item.type) {
      'comment' => l10n('activity.comment', [item.user.name]),
      'comment_reply' => l10n('activity.reply', [item.user.name]),
      'friend_added' => l10n('activity.friend_added', [item.user.name]),
      _ => item.user.name,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SeeliCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () {
          if (item.momentId != null) {
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => CommentThreadSheet(momentId: item.momentId!),
            );
          } else if (item.type == 'friend_added') {
            AppStore.shared.push(FriendProfileRoute(item.user.id));
          }
        },
        child: Row(
          children: [
            Avatar(initial: item.user.initial, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: c.ink),
              ),
            ),
            Text(
              DateText.relative(item.at),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendPostCard extends StatelessWidget {
  final FriendPost post;
  const _FriendPostCard({required this.post});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.shared;
    final c = SeeliColors.of(context);
    final onceBytes = store.onceImages[post.id];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SeeliCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(initial: post.author.initial, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.author.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        DateText.stamp(post.createdAt),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                  ),
                ),
                ShareTag(audience: post.shareAudience),
              ],
            ),
            const SizedBox(height: 12),
            if (onceBytes != null)
              _OncePhotoTile(
                post: post,
                bytes: onceBytes,
                onOpen: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => OncePhotoViewer(
                        post: post,
                        imageBytes: onceBytes,
                        liveFilePath: store.onceLiveFiles[post.id],
                      ),
                    ),
                  );
                },
              )
            else if (post.viewedAt == null)
              GestureDetector(
                onTap: () => store.viewOncePost(post),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Landscape(scene: post.scene, height: 190),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n('connect.tap_to_view_once'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: 0.55,
                    child: Landscape(scene: post.scene, height: 150),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n('connect.already_viewed'),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ),
                ],
              ),
            if (post.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              NoteText(text: post.note, size: 16),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => CommentThreadSheet(momentId: post.id),
                    );
                  },
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 17,
                    color: c.green,
                  ),
                  label: Text(
                    '${post.commentCount ?? 0}',
                    style: TextStyle(color: c.ink, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OncePhotoTile extends StatefulWidget {
  final FriendPost post;
  final Uint8List bytes;
  final VoidCallback onOpen;

  const _OncePhotoTile({
    required this.post,
    required this.bytes,
    required this.onOpen,
  });

  @override
  State<_OncePhotoTile> createState() => _OncePhotoTileState();
}

class _OncePhotoTileState extends State<_OncePhotoTile> {
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    scheduleMicrotask(() {
      if (mounted) setState(() => _opacity = 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final livePath = AppStore.shared.onceLiveFiles[widget.post.id];
    return AnimatedOpacity(
      opacity: _opacity,
      duration: const Duration(milliseconds: 350),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LivePhotoPlayer(
            liveFilePath: livePath,
            stillChild: Image.memory(
              widget.bytes,
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}
