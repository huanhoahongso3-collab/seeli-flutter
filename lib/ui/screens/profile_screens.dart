import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../social_buttons.dart';
import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final acc = store.account;
        final c = SeeliColors.of(context);

        return SeeliScreen(
      title: l10n('profile.title'),
      onBack: () => store.pop(),
      trailing: IconButton(
        onPressed: () => store.push(const MyQRRoute()),
        icon: Icon(Icons.qr_code_2_rounded, color: c.ink),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SeeliCard(
            child: Row(
              children: [
                Avatar(initial: acc?.initial ?? '?', size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        acc?.name ?? '',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        '@${acc?.handle ?? ''}',
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                      if ((acc?.bio ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          acc!.bio,
                          style: TextStyle(fontSize: 13, color: c.ink),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const EditProfileSheet(),
                    );
                  },
                  icon: Icon(Icons.edit_outlined, color: c.muted, size: 20),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                MenuRow(
                  title: l10n('profile.friends'),
                  value: '${store.friends.length}',
                  leading: Icon(Icons.people_outline, color: c.green),
                  onTap: () => store.push(const FriendsRoute()),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('profile.requests'),
                  value: store.friendRequests.incoming.isEmpty
                      ? null
                      : '${store.friendRequests.incoming.length}',
                  leading: Icon(Icons.person_add_outlined, color: c.green),
                  onTap: () => store.push(const RequestsRoute()),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('profile.my_qr'),
                  leading: Icon(Icons.qr_code_2_rounded, color: c.green),
                  onTap: () => store.push(const MyQRRoute()),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('profile.scan_qr'),
                  leading: Icon(Icons.qr_code_scanner_rounded, color: c.green),
                  onTap: () => store.push(const ScanRoute()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                MenuRow(
                  title: l10n('profile.privacy'),
                  leading: Icon(Icons.lock_outline, color: c.green),
                  onTap: () => store.push(const PrivacyRoute()),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('profile.verified'),
                  leading: Icon(Icons.verified_outlined, color: c.green),
                  onTap: () => store.push(const VerifiedRoute()),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('profile.settings'),
                  leading: Icon(Icons.settings_outlined, color: c.green),
                  onTap: () => store.push(const SettingsRoute()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
      },
    );
  }
}

class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key});

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  late final _nameCtrl =
      TextEditingController(text: AppStore.shared.account?.name ?? '');
  late final _handleCtrl =
      TextEditingController(text: AppStore.shared.account?.handle ?? '');
  late final _bioCtrl =
      TextEditingController(text: AppStore.shared.account?.bio ?? '');
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await ApiClient.shared.updateMe(
        name: _nameCtrl.text.trim(),
        bio: _bioCtrl.text.trim(),
        handle: _handleCtrl.text.trim().toLowerCase(),
      );
      AppStore.shared.account = updated;
      await AppStore.shared.refresh();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LabeledField(label: l10n('auth.name'), controller: _nameCtrl),
          const SizedBox(height: 12),
          LabeledField(label: l10n('auth.handle'), controller: _handleCtrl),
          const SizedBox(height: 12),
          LabeledField(
            label: l10n('profile.bio'),
            controller: _bioCtrl,
            maxLines: 2,
          ),
          ErrorText(_error),
          const SizedBox(height: 18),
          PrimaryButton(
            label: l10n('common.save'),
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);
        final friends = store.friends;

        return SeeliScreen(
          title: l10n('friends.title'),
          onBack: () => store.pop(),
          trailing: IconButton(
            onPressed: () => store.push(const ScanRoute()),
            icon: Icon(Icons.person_add_outlined, color: c.ink),
          ),
          child: friends.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: 64),
                  child: Center(
                    child: Text(
                      l10n('friends.empty'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                )
              : SeeliCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < friends.length; i++) ...[
                        if (i > 0) const HairLine(),
                        MenuRow(
                          title: friends[i].name,
                          subtitle: '@${friends[i].handle}',
                          leading: Avatar(initial: friends[i].initial, size: 38),
                          trailing: friends[i].isClose
                              ? Icon(Icons.star_rounded, color: c.sun, size: 20)
                              : null,
                          onTap: () =>
                              store.push(FriendProfileRoute(friends[i].id)),
                        ),
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class FriendProfileScreen extends StatefulWidget {
  final String friendId;
  const FriendProfileScreen({super.key, required this.friendId});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  final _memoCtrl = TextEditingController();
  Timer? _memoDebounce;

  Friend? get _friend => AppStore.shared.friends
      .where((f) => f.id == widget.friendId)
      .firstOrNull;

  @override
  void initState() {
    super.initState();
    _memoCtrl.text = _friend?.memo ?? '';
  }

  void _onMemoChanged(String value) {
    _memoDebounce?.cancel();
    _memoDebounce = Timer(const Duration(milliseconds: 800), () async {
      final f = _friend;
      if (f == null) return;
      try {
        final updated = await ApiClient.shared.updateFriend(f.id, memo: value);
        AppStore.shared.upsertFriend(updated);
      } catch (_) {}
    });
  }

  Future<void> _toggleClose(bool val) async {
    final f = _friend;
    if (f == null) return;
    try {
      final updated = await ApiClient.shared.updateFriend(f.id, close: val);
      AppStore.shared.upsertFriend(updated);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _toggleMuted(bool val) async {
    final f = _friend;
    if (f == null) return;
    try {
      final updated = await ApiClient.shared.updateFriend(f.id, muted: val);
      AppStore.shared.upsertFriend(updated);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _confirmAction({
    required String title,
    required String body,
    required Future<void> Function() action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n('common.confirm')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await action();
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
    _memoDebounce?.cancel();
    _memoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _friend;
    final c = SeeliColors.of(context);
    if (f == null) {
      return SeeliScreen(
        title: l10n('friends.title'),
        onBack: () => AppStore.shared.pop(),
        child: const SizedBox.shrink(),
      );
    }

    return SeeliScreen(
      title: f.name,
      onBack: () => AppStore.shared.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SeeliCard(
            child: Row(
              children: [
                Avatar(initial: f.initial, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        '@${f.handle}',
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                      if (f.bio.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(f.bio, style: TextStyle(fontSize: 13, color: c.ink)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(l10n('friend.close')),
                  value: f.isClose,
                  activeTrackColor: c.green,
                  onChanged: _toggleClose,
                ),
                const HairLine(),
                SwitchListTile(
                  title: Text(l10n('friend.mute')),
                  value: f.isMuted,
                  activeTrackColor: c.green,
                  onChanged: _toggleMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n('friend.memo'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _memoCtrl,
            maxLines: 3,
            onChanged: _onMemoChanged,
            decoration: InputDecoration(
              hintText: l10n('friend.memo.placeholder'),
              filled: true,
              fillColor: c.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: c.line),
              ),
            ),
          ),
          const SizedBox(height: 24),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                MenuRow(
                  title: l10n('friend.report'),
                  onTap: () => _confirmAction(
                    title: l10n('friend.report'),
                    body: l10n('friend.report.confirm', [f.name]),
                    action: () async {
                      await ApiClient.shared.reportUser(f.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n('friend.reported'))),
                        );
                      }
                    },
                  ),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('friend.block'),
                  titleColor: c.error,
                  onTap: () => _confirmAction(
                    title: l10n('friend.block'),
                    body: l10n('friend.block.confirm', [f.name]),
                    action: () async {
                      await ApiClient.shared.blockFriend(f.id);
                      await AppStore.shared.refresh();
                      if (context.mounted) AppStore.shared.pop();
                    },
                  ),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('friend.remove'),
                  titleColor: c.error,
                  onTap: () => _confirmAction(
                    title: l10n('friend.remove'),
                    body: l10n('friend.remove.confirm', [f.name]),
                    action: () async {
                      await ApiClient.shared.removeFriend(f.id);
                      await AppStore.shared.refresh();
                      if (context.mounted) AppStore.shared.pop();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FriendRequestsScreen extends StatefulWidget {
  const FriendRequestsScreen({super.key});

  @override
  State<FriendRequestsScreen> createState() => _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends State<FriendRequestsScreen> {
  Future<void> _accept(String userId) async {
    try {
      await ApiClient.shared.acceptFriendRequest(userId);
      await AppStore.shared.refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _decline(String userId) async {
    try {
      await ApiClient.shared.declineOrCancelFriendRequest(userId);
      await AppStore.shared.refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final reqs = AppStore.shared.friendRequests;
        final c = SeeliColors.of(context);
        return SeeliScreen(
          title: l10n('profile.requests'),
          onBack: () => AppStore.shared.pop(),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reqs.incoming.isEmpty && reqs.outgoing.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Center(
                child: Text(
                  l10n('requests.empty'),
                  style: TextStyle(color: c.muted),
                ),
              ),
            ),
          if (reqs.incoming.isNotEmpty) ...[
            SectionTitle(l10n('requests.incoming')),
            for (final r in reqs.incoming)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SeeliCard(
                  child: Row(
                    children: [
                      Avatar(initial: r.user.initial, size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.user.name,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('@${r.user.handle}',
                                style: TextStyle(fontSize: 12, color: c.muted)),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _decline(r.user.id),
                        child: Text(l10n('requests.decline')),
                      ),
                      ElevatedButton(
                        onPressed: () => _accept(r.user.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.green,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(l10n('requests.accept')),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (reqs.outgoing.isNotEmpty) ...[
            SectionTitle(l10n('requests.outgoing')),
            for (final r in reqs.outgoing)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SeeliCard(
                  child: Row(
                    children: [
                      Avatar(initial: r.user.initial, size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.user.name,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('@${r.user.handle}',
                                style: TextStyle(fontSize: 12, color: c.muted)),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _decline(r.user.id),
                        child: Text(l10n('common.cancel')),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
      },
    );
  }
}

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);
        return SeeliScreen(
          title: l10n('profile.privacy'),
          onBack: () => store.pop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(l10n('privacy.default_audience')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Audience.onlyMe,
                  Audience.closeFriends,
                  Audience.circle,
                ].map((aud) {
                  return SeeliChip(
                    label: aud.badge,
                    selected: store.defaultAudience == aud,
                    onTap: () => store.setDefaultAudience(aud),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SectionTitle(l10n('privacy.blocked')),
              if (store.blocked.isEmpty)
                Text(
                  l10n('privacy.blocked.empty'),
                  style: TextStyle(color: c.muted),
                )
              else
                SeeliCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < store.blocked.length; i++) ...[
                        if (i > 0) const HairLine(),
                        MenuRow(
                          title: store.blocked[i].name,
                          subtitle: '@${store.blocked[i].handle}',
                          trailing: TextButton(
                            onPressed: () async {
                              try {
                                await ApiClient.shared
                                    .unblock(store.blocked[i].id);
                                await store.refresh();
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(e.toString())),
                                  );
                                }
                              }
                            },
                            child: Text(l10n('privacy.unblock')),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class VerifiedScreen extends StatelessWidget {
  const VerifiedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliScreen(
      title: l10n('profile.verified'),
      onBack: () => AppStore.shared.pop(),
      child: SeeliCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_outlined, color: c.green, size: 32),
            const SizedBox(height: 12),
            Text(
              l10n('verified.title'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n('verified.body'),
              style: SeeliTheme.mincho(context, size: 15, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _serverCtrl = TextEditingController(text: ApiClient.shared.baseUrl);

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n('settings.delete_account')),
        content: Text(l10n('settings.delete_account.confirm')),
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
    if (ok != true) return;
    try {
      await ApiClient.shared.deleteMe();
      await AppStore.shared.clearSession();
    } on ApiException catch (e) {
      if (e.code == 'apple_reauth_required' && Platform.isIOS) {
        try {
          final code = await SocialAuthHelper.getAppleReauthCode();
          if (code != null && code.isNotEmpty) {
            await ApiClient.shared.deleteMe(appleAuthorizationCode: code);
            await AppStore.shared.clearSession();
          }
        } catch (err) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(err.toString())),
            );
          }
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);

        return SeeliScreen(
          title: l10n('profile.settings'),
          onBack: () => store.pop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(l10n('settings.language')),
              LanguageSwitch(onChanged: () {
                store.updateWidgets();
                if (mounted) setState(() {});
              }),
          const SizedBox(height: 16),
          SectionTitle(l10n('settings.appearance')),
          Wrap(
            spacing: 8,
            children: ['system', 'light', 'dark'].map((mode) {
              return SeeliChip(
                label: l10n('settings.appearance.$mode'),
                selected: store.appearance == mode,
                onTap: () => store.setAppearance(mode),
              );
            }).toList(),
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 12),
            SeeliCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                title: Text(l10n('settings.dynamic_color')),
                value: store.dynamicColor,
                activeTrackColor: c.green,
                onChanged: store.setDynamicColor,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SectionTitle(l10n('settings.notifications')),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(l10n('settings.notifications.reunion')),
                  value: store.notificationsEnabled,
                  activeTrackColor: c.green,
                  onChanged: store.setNotificationsEnabled,
                ),
                const HairLine(),
                SwitchListTile(
                  title: Text(l10n('settings.notifications.friends')),
                  value: store.friendPushEnabled,
                  activeTrackColor: c.green,
                  onChanged: store.setFriendPushEnabled,
                ),
              ],
            ),
          ),
          if (store.serverAllowsDemo) ...[
            const SizedBox(height: 16),
            SeeliCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                title: Text(l10n('settings.demo')),
                subtitle: Text(l10n('settings.demo.desc')),
                value: store.demoMode,
                activeTrackColor: c.green,
                onChanged: store.setDemoMode,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SectionTitle(l10n('settings.server')),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _serverCtrl,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: c.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () async {
                  await ApiClient.shared.setBaseUrl(_serverCtrl.text);
                  await store.checkHealth();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n('common.saved'))),
                    );
                  }
                },
                child: Text(l10n('common.save')),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SeeliCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                MenuRow(
                  title: l10n('settings.terms'),
                  onTap: () => launchUrl(
                    Uri.parse('https://seeli.cam/terms'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                const HairLine(),
                MenuRow(
                  title: l10n('settings.privacy_policy'),
                  onTap: () => launchUrl(
                    Uri.parse('https://seeli.cam/privacy'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SoftButton(
            label: l10n('settings.logout'),
            onPressed: store.logout,
          ),
          const SizedBox(height: 10),
          SoftButton(
            label: l10n('settings.delete_account'),
            textColor: c.error,
            onPressed: _deleteAccount,
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
      },
    );
  }
}
