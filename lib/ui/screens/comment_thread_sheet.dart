import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/date_text.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../theme.dart';

class CommentThreadSheet extends StatefulWidget {
  final String momentId;
  const CommentThreadSheet({super.key, required this.momentId});

  @override
  State<CommentThreadSheet> createState() => _CommentThreadSheetState();
}

class _CommentThreadSheetState extends State<CommentThreadSheet> {
  final _inputCtrl = TextEditingController();
  CommentThread? _thread;
  bool _loading = true;
  bool _sending = false;
  String _visibility = 'owner'; // 'owner' | 'circle'
  ThreadComment? _replyingTo;
  ThreadComment? _editing;
  int _lastSeenVersion = AppStore.shared.commentsVersion;

  @override
  void initState() {
    super.initState();
    AppStore.shared.addListener(_onStoreChange);
    _load();
  }

  void _onStoreChange() {
    if (AppStore.shared.commentsVersion != _lastSeenVersion) {
      _lastSeenVersion = AppStore.shared.commentsVersion;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final t = await ApiClient.shared.commentThread(widget.momentId);
      if (mounted) {
        setState(() {
          _thread = t;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      if (_editing != null) {
        await ApiClient.shared.editComment(
          momentId: widget.momentId,
          commentId: _editing!.id,
          text: text,
        );
      } else {
        await ApiClient.shared.postComment(
          momentId: widget.momentId,
          text: text,
          visibility: (_thread?.isOwner == true) ? 'circle' : _visibility,
          parentId: _replyingTo?.id,
        );
      }
      if (!mounted) return;
      _inputCtrl.clear();
      _replyingTo = null;
      _editing = null;
      await _load();
      await AppStore.shared.refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _approve(ThreadComment c, bool approve) async {
    try {
      await ApiClient.shared.approveComment(
        momentId: widget.momentId,
        commentId: c.id,
        approve: approve,
      );
      await _load();
      await AppStore.shared.refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _delete(ThreadComment comment) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n('comments.delete.title')),
        content: Text(l10n('comments.delete.body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n('common.delete')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ApiClient.shared.deleteComment(
          momentId: widget.momentId,
          commentId: comment.id,
        );
        if (!mounted) return;
        if (_editing?.id == comment.id) {
          _editing = null;
          _inputCtrl.clear();
        }
        if (_replyingTo?.id == comment.id) {
          _replyingTo = null;
        }
        await _load();
        await AppStore.shared.refresh();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    AppStore.shared.removeListener(_onStoreChange);
    _inputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    final comments = _thread?.comments ?? const [];
    final isOwner = _thread?.isOwner ?? false;
    final roots = comments.where((x) => x.parentId == null).toList();
    final childrenByParent = <String, List<ThreadComment>>{};
    for (final item in comments.where((x) => x.parentId != null)) {
      childrenByParent.putIfAbsent(item.parentId!, () => []).add(item);
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    Text(
                      l10n('comments.title'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const HairLine(),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : roots.isEmpty
                        ? Center(
                            child: Text(
                              l10n('comments.empty'),
                              style: TextStyle(color: c.muted),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: roots.length,
                            itemBuilder: (_, i) {
                              final root = roots[i];
                              final replies =
                                  childrenByParent[root.id] ?? const [];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _CommentBubble(
                                    comment: root,
                                    isOwner: isOwner,
                                    onReply: () => setState(() {
                                      _editing = null;
                                      _replyingTo = root;
                                    }),
                                    onEdit: root.mine
                                        ? () => setState(() {
                                              _replyingTo = null;
                                              _editing = root;
                                              _inputCtrl.text = root.text;
                                            })
                                        : null,
                                    onDelete: (root.mine || isOwner)
                                        ? () => _delete(root)
                                        : null,
                                    onApprove: (isOwner && root.isPending)
                                        ? (ok) => _approve(root, ok)
                                        : null,
                                  ),
                                  for (final r in replies)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 28),
                                      child: _CommentBubble(
                                        comment: r,
                                        isOwner: isOwner,
                                        onEdit: r.mine
                                            ? () => setState(() {
                                                  _replyingTo = null;
                                                  _editing = r;
                                                  _inputCtrl.text = r.text;
                                                })
                                            : null,
                                        onDelete: (r.mine || isOwner)
                                            ? () => _delete(r)
                                            : null,
                                        onApprove: (isOwner && r.isPending)
                                            ? (ok) => _approve(r, ok)
                                            : null,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
              ),
              const HairLine(),
              if (!isOwner && _editing == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      SeeliChip(
                        label: l10n('comments.visibility.owner'),
                        selected: _visibility == 'owner',
                        onTap: () => setState(() => _visibility = 'owner'),
                      ),
                      const SizedBox(width: 8),
                      SeeliChip(
                        label: l10n('comments.visibility.circle'),
                        selected: _visibility == 'circle',
                        onTap: () => setState(() => _visibility = 'circle'),
                      ),
                    ],
                  ),
                ),
              if (_replyingTo != null || _editing != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Row(
                    children: [
                      Text(
                        _editing != null
                            ? l10n('comments.editing')
                            : l10n('comments.replying_to', [
                                _replyingTo!.author.name,
                              ]),
                        style: TextStyle(fontSize: 12, color: c.green),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() {
                          _replyingTo = null;
                          _editing = null;
                          _inputCtrl.clear();
                        }),
                        child: Icon(Icons.close, size: 16, color: c.muted),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        decoration: InputDecoration(
                          hintText: l10n('comments.placeholder'),
                          filled: true,
                          fillColor: c.card,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send_rounded, color: c.green),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentBubble extends StatelessWidget {
  final ThreadComment comment;
  final bool isOwner;
  final VoidCallback? onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final void Function(bool)? onApprove;

  const _CommentBubble({
    required this.comment,
    required this.isOwner,
    this.onReply,
    this.onEdit,
    this.onDelete,
    this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SeeliCard(
        padding: const EdgeInsets.all(12),
        radius: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(initial: comment.author.initial, size: 26),
                const SizedBox(width: 8),
                Text(
                  comment.author.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  DateText.relative(comment.createdAt),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                const Spacer(),
                if (comment.isPending)
                  Capsule(
                    text: l10n('comments.pending'),
                    background: c.sun.withValues(alpha: 0.35),
                  )
                else if (comment.visibility == 'owner')
                  Capsule(text: l10n('comments.private_badge')),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              comment.text,
              style: TextStyle(fontSize: 14, color: c.ink),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (onReply != null)
                  _ActionLink(l10n('comments.reply'), onReply!),
                if (onEdit != null) ...[
                  const SizedBox(width: 14),
                  _ActionLink(l10n('common.edit'), onEdit!),
                ],
                if (onDelete != null) ...[
                  const SizedBox(width: 14),
                  _ActionLink(l10n('common.delete'), onDelete!, color: c.error),
                ],
                if (onApprove != null) ...[
                  const Spacer(),
                  TextButton(
                    onPressed: () => onApprove!(false),
                    child: Text(l10n('comments.keep_private')),
                  ),
                  TextButton(
                    onPressed: () => onApprove!(true),
                    child: Text(l10n('comments.approve')),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _ActionLink(this.label, this.onTap, {this.color});

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: color ?? c.muted,
        ),
      ),
    );
  }
}
