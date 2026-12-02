import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/date_text.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../landscape.dart';
import '../live_photo.dart';
import '../theme.dart';
import 'comment_thread_sheet.dart';

class ReunionScreen extends StatefulWidget {
  final String momentId;
  const ReunionScreen({super.key, required this.momentId});

  @override
  State<ReunionScreen> createState() => _ReunionScreenState();
}

class _ReunionScreenState extends State<ReunionScreen> {
  Moment? _moment;
  bool _loading = true;
  bool _firstReveal = false;
  double _revealProgress = 1.0;
  final _reflectionCtrl = TextEditingController();
  bool _savingReflection = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReunionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.momentId != widget.momentId) {
      _moment = null;
      _loading = true;
      _firstReveal = false;
      _revealProgress = 1.0;
      _reflectionCtrl.clear();
      _load();
    }
  }

  Future<void> _load() async {
    final existing = AppStore.shared.moments
        .where((m) => m.id == widget.momentId)
        .firstOrNull;
    if (existing != null && existing.isRevealed) {
      _moment = existing;
      _reflectionCtrl.text = existing.reflection ?? '';
      setState(() => _loading = false);
      return;
    }

    try {
      final reunited = await ApiClient.shared.reuniteMoment(widget.momentId);
      AppStore.shared.upsertMoment(reunited);
      _moment = reunited;
      _reflectionCtrl.text = reunited.reflection ?? '';
      _firstReveal = true;
      _revealProgress = 0.0;
      if (mounted) setState(() => _loading = false);
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _revealProgress = 1.0);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveReflection() async {
    if (_moment == null || _savingReflection) return;
    setState(() => _savingReflection = true);
    try {
      final updated = await ApiClient.shared.updateReflection(
        _moment!.id,
        _reflectionCtrl.text.trim(),
      );
      AppStore.shared.upsertMoment(updated);
      if (mounted) setState(() => _moment = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _savingReflection = false);
    }
  }

  Future<void> _delete() async {
    if (_moment == null || _deleting) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n('reunion.delete.title')),
        content: Text(l10n('reunion.delete.body')),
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
      setState(() => _deleting = true);
      try {
        final id = _moment!.id;
        await ApiClient.shared.deleteMoment(id);
        AppStore.shared.removeMoment(id);
        if (mounted) AppStore.shared.pop();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      } finally {
        if (mounted) setState(() => _deleting = false);
      }
    }
  }

  @override
  void dispose() {
    _reflectionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliScreen(
      title: l10n('reunion.title'),
      onBack: () => AppStore.shared.pop(),
      trailing: _moment != null
          ? IconButton(
              onPressed: _deleting ? null : _delete,
              icon: Icon(Icons.delete_outline, color: c.muted),
            )
          : null,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.only(top: 100),
              child: Center(child: CircularProgressIndicator()),
            )
          : _moment == null
              ? Center(child: Text(l10n('reunion.not_found')))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateText.long(_moment!.createdAt),
                      style: SeeliTheme.mincho(context, size: 15, color: c.muted),
                    ),
                    const SizedBox(height: 14),
                    if (_moment!.photoUrl != null)
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: _firstReveal ? 0.0 : 1.0,
                          end: _revealProgress,
                        ),
                        duration: const Duration(milliseconds: 2200),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) {
                          final blur = (1.0 - t) * 26.0;
                          final scale = 1.08 - (t * 0.08);
                          final opacity = 0.4 + (t * 0.6);
                          return Opacity(
                            opacity: opacity,
                            child: Transform.scale(
                              scale: scale,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: blur,
                                    sigmaY: blur,
                                  ),
                                  child: child,
                                ),
                              ),
                            ),
                          );
                        },
                        child: LivePhotoPlayer(
                          liveUrl: _moment!.liveUrl,
                          stillChild: Image.network(
                            _moment!.photoUrl!,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Landscape(
                              scene: _moment!.id.hashCode,
                              height: 240,
                            ),
                          ),
                        ),
                      ),
                    if (_moment!.note.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      NoteText(text: _moment!.note, size: 18),
                    ],
                    if (_moment!.placeName != null &&
                        _moment!.placeName!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      MetaText(text: _moment!.placeName!),
                    ],
                    if (_moment!.futureNote != null &&
                        _moment!.futureNote!.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SeeliCard(
                        color: c.greenPale.withValues(alpha: 0.45),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n('reunion.future_note'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.green,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _moment!.futureNote!,
                              style: SeeliTheme.mincho(context, size: 15),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    LabeledField(
                      label: l10n('reunion.reflection'),
                      controller: _reflectionCtrl,
                      hint: l10n('reunion.reflection.placeholder'),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 10),
                    SoftButton(
                      label: _savingReflection
                          ? l10n('common.saving')
                          : l10n('reunion.reflection.save'),
                      onPressed: _savingReflection ? null : _saveReflection,
                    ),
                    if (_moment!.sharedWith != Audience.onlyMe) ...[
                      const SizedBox(height: 14),
                      SoftButton(
                        label: '${l10n('comments.title')} (${_moment!.commentCount})',
                        onPressed: () {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) =>
                                CommentThreadSheet(momentId: _moment!.id),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 28),
                  ],
                ),
    );
  }
}
