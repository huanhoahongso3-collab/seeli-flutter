import 'package:flutter/material.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../components.dart';
import '../theme.dart';

class WhatsNewSheet extends StatelessWidget {
  static const currentVersion = '1.4';
  const WhatsNewSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const EyeLogo(size: 28),
                const SizedBox(width: 10),
                Text(
                  l10n('whats_new.title'),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n('whats_new.body'),
              style: SeeliTheme.mincho(context, size: 15, color: c.ink),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: l10n('common.ok'),
              onPressed: () async {
                await AppStore.shared.markWhatsNewSeen(currentVersion);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
