import 'package:flutter/material.dart';
import '../../core/app_store.dart';
import '../../core/models.dart';
import '../components.dart';
import '../theme.dart';

class SurveySheet extends StatefulWidget {
  final SurveyDue survey;
  const SurveySheet({super.key, required this.survey});

  @override
  State<SurveySheet> createState() => _SurveySheetState();
}

class _SurveySheetState extends State<SurveySheet> {
  final Map<String, dynamic> _answers = {};
  final Map<String, TextEditingController> _textCtrls = {};
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    for (final entry in _textCtrls.entries) {
      _answers[entry.key] = entry.value.text.trim();
    }
    for (final q in widget.survey.questions) {
      if (!q.required) continue;
      final ans = _answers[q.id];
      final missing = ans == null ||
          (ans is String && ans.trim().isEmpty) ||
          (ans is List && ans.isEmpty);
      if (missing) {
        setState(() => _error = q.title);
        return;
      }
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppStore.shared.submitSurvey(widget.survey.milestone, _answers);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Khảo sát ${widget.survey.milestone} ngày',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 16),
              for (final q in widget.survey.questions) ...[
                Text(
                  q.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (q.type == 'scale')
                  Wrap(
                    spacing: 8,
                    children: [1, 2, 3, 4, 5].map((n) {
                      return SeeliChip(
                        label: '$n',
                        selected: _answers[q.id] == n,
                        onTap: () => setState(() => _answers[q.id] = n),
                      );
                    }).toList(),
                  )
                else if (q.type == 'choice')
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: q.options.map((opt) {
                      return SeeliChip(
                        label: opt,
                        selected: _answers[q.id] == opt,
                        onTap: () => setState(() => _answers[q.id] = opt),
                      );
                    }).toList(),
                  )
                else if (q.type == 'multi')
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: q.options.map((opt) {
                      final list = (_answers[q.id] as List<String>?) ?? [];
                      final sel = list.contains(opt);
                      return SeeliChip(
                        label: opt,
                        selected: sel,
                        onTap: () {
                          setState(() {
                            final next = List<String>.from(list);
                            if (sel) {
                              next.remove(opt);
                            } else {
                              next.add(opt);
                            }
                            _answers[q.id] = next;
                          });
                        },
                      );
                    }).toList(),
                  )
                else
                  TextField(
                    controller: _textCtrls.putIfAbsent(
                      q.id,
                      () => TextEditingController(),
                    ),
                    maxLines: 2,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              ErrorText(_error),
              if (_error != null) const SizedBox(height: 12),
              PrimaryButton(
                label: 'Gửi',
                loading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
