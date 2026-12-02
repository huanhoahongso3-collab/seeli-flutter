import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../../core/services.dart';
import '../components.dart';
import '../theme.dart';

class PostScreen extends StatefulWidget {
  const PostScreen({super.key});

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _noteCtrl = TextEditingController();
  final _futureCtrl = TextEditingController();
  int _secondsLeft = 60;
  Timer? _timer;
  bool _loadingPlace = false;

  @override
  void initState() {
    super.initState();
    final draft = AppStore.shared.activeDraft;
    if (draft != null) {
      _noteCtrl.text = draft.note;
      _futureCtrl.text = draft.futureNote;
      if (draft.recordPlace && draft.placeName == null) {
        _fetchPlace();
      }
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        _autoSaveAndExit();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _fetchPlace() async {
    setState(() => _loadingPlace = true);
    final place = await LocationService.currentPlaceName();
    if (!mounted) return;
    AppStore.shared.activeDraft?.placeName = place;
    setState(() => _loadingPlace = false);
  }

  Future<void> _autoSaveAndExit() async {
    final draft = AppStore.shared.activeDraft;
    if (draft != null) {
      draft.note = _noteCtrl.text.trim();
      draft.futureNote = _futureCtrl.text.trim();
      draft.audience = Audience.onlyMe;
      await AppStore.shared.commitDraft();
    }
    if (mounted) AppStore.shared.popToRoot();
  }

  void _next() {
    _timer?.cancel();
    final draft = AppStore.shared.activeDraft;
    if (draft != null) {
      draft.note = _noteCtrl.text.trim();
      draft.futureNote = _futureCtrl.text.trim();
    }
    AppStore.shared.push(const AudienceRoute());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _noteCtrl.dispose();
    _futureCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.shared;
    final draft = store.activeDraft;
    final c = SeeliColors.of(context);

    return SeeliScreen(
      title: l10n('post.title'),
      onBack: () {
        store.activeDraft = null;
        store.pop();
      },
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: _secondsLeft <= 10 ? c.error.withValues(alpha: 0.15) : c.card,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${_secondsLeft}s',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _secondsLeft <= 10 ? c.error : c.muted,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n('post.subtitle'),
            style: SeeliTheme.mincho(context, size: 15, color: c.muted),
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: l10n('post.note.label'),
            controller: _noteCtrl,
            hint: l10n('post.note.placeholder'),
            maxLines: 3,
            maxLength: 80,
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n('post.future.label'),
            controller: _futureCtrl,
            hint: l10n('post.future.placeholder'),
            maxLines: 3,
            maxLength: 500,
          ),
          const SizedBox(height: 14),
          SeeliCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.place_outlined, size: 20, color: c.green),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n('post.place.label'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        _loadingPlace
                            ? l10n('post.place.loading')
                            : (draft?.recordPlace == true
                                ? (draft?.placeName ?? l10n('post.place.none'))
                                : l10n('post.place.off')),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: draft?.recordPlace ?? true,
                  activeTrackColor: c.green,
                  onChanged: (v) {
                    setState(() {
                      draft?.recordPlace = v;
                    });
                    if (v && draft?.placeName == null) {
                      _fetchPlace();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: l10n('post.next'),
            onPressed: _next,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class AudienceScreen extends StatefulWidget {
  const AudienceScreen({super.key});

  @override
  State<AudienceScreen> createState() => _AudienceScreenState();
}

class _AudienceScreenState extends State<AudienceScreen> {
  Audience _selected = AppStore.shared.activeDraft?.audience ?? Audience.onlyMe;
  List<String> _recipients = List.from(
    AppStore.shared.activeDraft?.recipients ?? const [],
  );
  DailyLimits? _limits;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadLimits();
  }

  Future<void> _loadLimits() async {
    try {
      final lim = await ApiClient.shared.limits();
      if (mounted) setState(() => _limits = lim);
    } catch (_) {}
  }

  int _remainingQuota() {
    if (_limits == null) return 0;
    final nowUtc = DateTime.now().toUtc();
    bool isToday(PendingUpload o) {
      final d = o.createdAt.toUtc();
      return d.year == nowUtc.year &&
          d.month == nowUtc.month &&
          d.day == nowUtc.day;
    }

    final outboxPrivate = AppStore.shared.outbox
        .where((o) => o.audience == Audience.onlyMe && isToday(o))
        .length;
    final outboxShared = AppStore.shared.outbox
        .where((o) => o.audience != Audience.onlyMe && isToday(o))
        .length;
    final raw = _selected == Audience.onlyMe
        ? _limits!.priv.remaining - outboxPrivate
        : _limits!.shared.remaining - outboxShared;
    return raw < 0 ? 0 : raw;
  }

  bool _isLimitReached() {
    if (_limits == null) return false;
    return _remainingQuota() <= 0;
  }

  Future<void> _commit() async {
    if (_submitting) return;
    if (_isLimitReached()) {
      _showLimitDialog();
      return;
    }
    setState(() => _submitting = true);
    try {
      final draft = AppStore.shared.activeDraft;
      if (draft != null) {
        draft.audience = _selected;
        draft.recipients = _selected == Audience.selected ? _recipients : [];
        await AppStore.shared.commitDraft();
      }
      if (!mounted) return;
      AppStore.shared.push(const PostedRoute());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showLimitDialog() {
    final donateUrl = _limits?.donateUrl;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n('limits.reached.title')),
        content: Text(l10n('limits.reached.body')),
        actions: [
          if (donateUrl != null && donateUrl.isNotEmpty)
            TextButton(
              onPressed: () {
                final uri = Uri.tryParse(donateUrl);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
                Navigator.pop(ctx);
              },
              child: Text(l10n('limits.donate')),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n('common.ok')),
          ),
        ],
      ),
    );
  }

  Future<void> _openCloseFriendsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CloseFriendsSheet(),
    );
    if (mounted) setState(() {});
  }

  void _openFriendPicker() async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FriendPickerSheet(initial: _recipients),
    );
    if (picked != null && mounted) {
      setState(() => _recipients = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    final closeCount = AppStore.shared.friends.where((f) => f.isClose).length;

    return SeeliScreen(
      title: l10n('audience.title'),
      onBack: () => AppStore.shared.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AudienceOption(
            audience: Audience.onlyMe,
            title: l10n('audience.onlyMe'),
            subtitle: l10n('audience.onlyMe.desc'),
            selected: _selected == Audience.onlyMe,
            onTap: () => setState(() => _selected = Audience.onlyMe),
          ),
          const SizedBox(height: 10),
          _AudienceOption(
            audience: Audience.closeFriends,
            title: l10n('audience.close'),
            subtitle: '${l10n('audience.close.desc')} ($closeCount)',
            selected: _selected == Audience.closeFriends,
            onTap: () => setState(() => _selected = Audience.closeFriends),
            trailing: TextButton(
              onPressed: _openCloseFriendsSheet,
              child: Text(l10n('common.edit')),
            ),
          ),
          const SizedBox(height: 10),
          _AudienceOption(
            audience: Audience.selected,
            title: l10n('audience.selected'),
            subtitle: '${l10n('audience.selected.desc')} (${_recipients.length})',
            selected: _selected == Audience.selected,
            onTap: () {
              setState(() => _selected = Audience.selected);
              if (_recipients.isEmpty) _openFriendPicker();
            },
            trailing: TextButton(
              onPressed: _openFriendPicker,
              child: Text(l10n('common.choose')),
            ),
          ),
          const SizedBox(height: 10),
          _AudienceOption(
            audience: Audience.circle,
            title: l10n('audience.circle'),
            subtitle: l10n('audience.circle.desc'),
            selected: _selected == Audience.circle,
            onTap: () => setState(() => _selected = Audience.circle),
          ),
          const SizedBox(height: 10),
          Opacity(
            opacity: 0.45,
            child: _AudienceOption(
              audience: Audience.everyone,
              title: l10n('audience.public'),
              subtitle: l10n('audience.public.coming_soon'),
              selected: false,
              onTap: () {},
            ),
          ),
          if (_limits != null) ...[
            const SizedBox(height: 16),
            Text(
              l10n('limits.remaining', [_remainingQuota()]),
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ],
          const SizedBox(height: 24),
          PrimaryButton(
            label: l10n('audience.release'),
            loading: _submitting,
            onPressed: _commit,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _AudienceOption extends StatelessWidget {
  final Audience audience;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  const _AudienceOption({
    required this.audience,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliCard(
      color: selected ? c.greenPale : c.card,
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? c.green : c.muted,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class CloseFriendsSheet extends StatefulWidget {
  const CloseFriendsSheet({super.key});

  @override
  State<CloseFriendsSheet> createState() => _CloseFriendsSheetState();
}

class _CloseFriendsSheetState extends State<CloseFriendsSheet> {
  @override
  Widget build(BuildContext context) {
    final friends = AppStore.shared.friends;
    final c = SeeliColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n('audience.close'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 12),
            if (friends.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  l10n('friends.empty'),
                  style: TextStyle(color: c.muted),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: friends.length,
                  itemBuilder: (_, i) {
                    final f = friends[i];
                    return CheckboxListTile(
                      value: f.isClose,
                      activeColor: c.green,
                      secondary: Avatar(initial: f.initial, size: 36),
                      title: Text(f.name),
                      subtitle: Text('@${f.handle}'),
                      onChanged: (val) async {
                        try {
                          final updated = await ApiClient.shared
                              .updateFriend(f.id, close: val ?? false);
                          AppStore.shared.upsertFriend(updated);
                          if (mounted) setState(() {});
                        } catch (_) {}
                      },
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: l10n('common.done'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class FriendPickerSheet extends StatefulWidget {
  final List<String> initial;
  const FriendPickerSheet({super.key, required this.initial});

  @override
  State<FriendPickerSheet> createState() => _FriendPickerSheetState();
}

class _FriendPickerSheetState extends State<FriendPickerSheet> {
  late final Set<String> _picked = Set.from(widget.initial);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    final friends = AppStore.shared.friends.where((f) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return f.name.toLowerCase().contains(q) ||
          f.handle.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(
                hintText: l10n('common.search'),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: friends.length,
                itemBuilder: (_, i) {
                  final f = friends[i];
                  return CheckboxListTile(
                    value: _picked.contains(f.id),
                    activeColor: c.green,
                    secondary: Avatar(initial: f.initial, size: 36),
                    title: Text(f.name),
                    subtitle: Text('@${f.handle}'),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _picked.add(f.id);
                        } else {
                          _picked.remove(f.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: l10n('common.done'),
              onPressed: () => Navigator.pop(context, _picked.toList()),
            ),
          ],
        ),
      ),
    );
  }
}

class PostedScreen extends StatefulWidget {
  const PostedScreen({super.key});

  @override
  State<PostedScreen> createState() => _PostedScreenState();
}

class _PostedScreenState extends State<PostedScreen> {
  int _step = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _step = 1);
    });
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _step = 2);
    });
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _step = 3);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) AppStore.shared.popToRoot();
      },
      child: SeeliScreen(
        scrollable: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedOpacity(
                opacity: _step >= 1 ? 1 : 0,
                duration: const Duration(milliseconds: 700),
                child: const EyeLogo(size: 52),
              ),
              const SizedBox(height: 20),
              AnimatedOpacity(
                opacity: _step >= 2 ? 1 : 0,
                duration: const Duration(milliseconds: 700),
                child: Column(
                  children: [
                    Text(
                      l10n('posted.title'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n('posted.body'),
                      style: SeeliTheme.mincho(
                        context,
                        size: 15,
                        color: c.muted,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 36),
              AnimatedOpacity(
                opacity: _step >= 3 ? 1 : 0,
                duration: const Duration(milliseconds: 700),
                child: PrimaryButton(
                  label: l10n('posted.done'),
                  onPressed: () => AppStore.shared.popToRoot(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
