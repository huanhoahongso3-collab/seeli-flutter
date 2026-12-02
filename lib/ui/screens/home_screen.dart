import 'package:flutter/material.dart';
import '../../core/app_store.dart';
import '../../core/date_text.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);
        final due = store.dueMoments;
        final sleeping = store.sleepingCount;
        final badge = store.connectBadgeCount;
        final initial = store.account?.initial ?? '?';

        return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar
              Row(
                children: [
                  const EyeLogo(size: 28),
                  const SizedBox(width: 10),
                  Text(
                    'SEELI',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.5,
                      color: c.ink,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => store.push(const ProfileRoute()),
                    child: Avatar(initial: initial, size: 36),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Localized date
              Text(
                DateText.header(store.now),
                style: SeeliTheme.mincho(context, size: 15, color: c.muted),
              ),
              const SizedBox(height: 12),
              Text(
                l10n('home.prompt'),
                style: SeeliTheme.mincho(
                  context,
                  size: 26,
                  weight: FontWeight.w500,
                  color: c.ink,
                ),
              ),
              const Spacer(),
              // Reunion Banner or Sleeping count
              if (due.isNotEmpty)
                _ReunionBanner(
                  count: due.length,
                  onTap: () => store.push(ReunionRoute(due.first.id)),
                )
              else if (sleeping > 0)
                Center(
                  child: Text(
                    l10n('home.sleeping', [sleeping]),
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ),
              const Spacer(),
              // Camera CTA
              Center(
                child: GestureDetector(
                  onTap: () => store.push(const CameraRoute()),
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      color: c.green,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: c.green.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  l10n('home.shoot'),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
              const Spacer(),
              // Bottom Navigation Links
              Row(
                children: [
                  Expanded(
                    child: SeeliCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      onTap: () => store.push(const ConnectRoute()),
                      child: Row(
                        children: [
                          Icon(Icons.people_outline, size: 19, color: c.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n('home.connect'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: c.ink,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (badge > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.green,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$badge',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SeeliCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      onTap: () => store.push(const MemoriesRoute()),
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_stories_outlined,
                            size: 19,
                            color: c.green,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n('home.memories'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: c.ink,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}

class _ReunionBanner extends StatefulWidget {
  final int count;
  final VoidCallback onTap;

  const _ReunionBanner({required this.count, required this.onTap});

  @override
  State<_ReunionBanner> createState() => _ReunionBannerState();
}

class _ReunionBannerState extends State<_ReunionBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final glow = 0.12 + _ctrl.value * 0.18;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: c.sun.withValues(alpha: glow),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: child,
        );
      },
      child: SeeliCard(
        color: c.surface,
        onTap: widget.onTap,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.sun.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.wb_sunny_outlined, color: c.ink, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n('home.reunion.ready'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  Text(
                    l10n('home.reunion.count', [widget.count]),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}
