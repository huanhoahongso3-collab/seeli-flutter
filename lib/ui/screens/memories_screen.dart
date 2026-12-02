import 'package:flutter/material.dart';
import '../../core/app_store.dart';
import '../../core/date_text.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../landscape.dart';
import '../live_photo.dart';
import '../theme.dart';

class MemoriesScreen extends StatelessWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final store = AppStore.shared;
        final c = SeeliColors.of(context);
        final moments = store.allMoments;

        // Group by Year-Month
        final groups = <(int, int), List<Moment>>{};
        for (final m in moments) {
          final local = m.createdAt.toLocal();
          final key = (local.year, local.month);
          groups.putIfAbsent(key, () => []).add(m);
        }

        return SeeliScreen(
          title: l10n('memories.title'),
          onBack: () => store.pop(),
          scrollable: false,
          padding: EdgeInsets.zero,
          child: RefreshIndicator(
            color: c.green,
            onRefresh: store.refresh,
            child: moments.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 120),
                      Center(
                        child: Text(
                          l10n('memories.empty'),
                          style: SeeliTheme.mincho(
                            context,
                            size: 15,
                            color: c.muted,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    children: [
                      for (final entry in groups.entries) ...[
                        SectionTitle(
                          DateText.monthTitle(entry.key.$1, entry.key.$2),
                        ),
                        ...entry.value.map((m) => _MemoryCard(moment: m)),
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

class _MemoryCard extends StatelessWidget {
  final Moment moment;
  const _MemoryCard({required this.moment});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.shared;
    final c = SeeliColors.of(context);
    final isDue = !moment.isRevealed && !moment.revealAt.isAfter(store.now);
    final isJa = L10n.shared.language == AppLanguage.ja;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SeeliCard(
        onTap: () {
          if (moment.isPending == true) return;
          if (moment.isRevealed || isDue) {
            store.push(ReunionRoute(moment.id));
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  DateText.stamp(moment.createdAt),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                const Spacer(),
                ShareTag(audience: moment.sharedWith),
              ],
            ),
            const SizedBox(height: 10),
            if (moment.isPending == true)
              Row(
                children: [
                  Icon(Icons.cloud_upload_outlined, size: 18, color: c.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n('memories.uploading'),
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ],
              )
            else if (moment.isRevealed && moment.photoUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  moment.photoUrl!,
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Landscape(scene: moment.id.hashCode, height: 120),
                ),
              )
            else if (isDue)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: c.sun.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wb_sunny_outlined, color: c.ink, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n('memories.ready'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.ink),
                  ],
                ),
              )
            else
              Row(
                children: [
                  Icon(Icons.bedtime_outlined, size: 17, color: c.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n('memories.sleeping_until', [
                        DateText.long(moment.revealAt),
                      ]),
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ],
              ),
            if (moment.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (isJa && moment.note.isMostlyCJK)
                Align(
                  alignment: Alignment.centerRight,
                  child: NoteText(text: moment.note, size: 16),
                )
              else
                NoteText(text: moment.note, size: 16),
            ],
            if (moment.placeName != null && moment.placeName!.isNotEmpty) ...[
              const SizedBox(height: 8),
              MetaText(text: moment.placeName!),
            ],
          ],
        ),
      ),
    );
  }
}
