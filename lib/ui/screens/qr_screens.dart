import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../components.dart';
import '../theme.dart';

class MyQRScreen extends StatefulWidget {
  const MyQRScreen({super.key});

  @override
  State<MyQRScreen> createState() => _MyQRScreenState();
}

class _MyQRScreenState extends State<MyQRScreen> {
  bool _rotating = false;

  Future<void> _rotate() async {
    setState(() => _rotating = true);
    try {
      final updated = await ApiClient.shared.rotateInvite();
      AppStore.shared.updateAccount(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _rotating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppStore.shared, L10n.shared]),
      builder: (context, _) {
        final acc = AppStore.shared.account;
        final c = SeeliColors.of(context);
        final code = acc?.inviteCode ?? '';
        final invite = FriendInvite(code: code, name: acc?.name ?? '');

        return SeeliScreen(
      title: l10n('qr.my_title'),
      onBack: () => AppStore.shared.pop(),
      child: Center(
        child: Column(
          children: [
            const SizedBox(height: 16),
            SeeliCard(
              color: Colors.white,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  if (code.isNotEmpty)
                    QrImageView(
                      data: invite.url,
                      version: QrVersions.auto,
                      size: 220,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF2F302B),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF2F302B),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    code,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      color: Color(0xFF2F302B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n('qr.my_hint'),
              style: TextStyle(fontSize: 13, color: c.muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SoftButton(
              label: _rotating ? l10n('common.loading') : l10n('qr.rotate'),
              onPressed: _rotating ? null : _rotate,
            ),
          ],
        ),
      ),
    );
      },
    );
  }
}

class QRScanScreen extends StatefulWidget {
  const QRScanScreen({super.key});

  @override
  State<QRScanScreen> createState() => _QRScanScreenState();
}

class _QRScanScreenState extends State<QRScanScreen> {
  final _codeCtrl = TextEditingController();
  bool _handled = false;
  String? _manualError;

  bool _handleCode(String raw) {
    if (_handled) return true;
    final invite = FriendInvite.parse(raw);
    if (invite == null) return false;
    _handled = true;
    HapticFeedback.mediumImpact();
    AppStore.shared.pop();
    AppStore.shared.pendingInvite = invite;
    AppStore.shared.refreshClock();
    return true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliScreen(
      title: l10n('qr.scan_title'),
      onBack: () => AppStore.shared.pop(),
      scrollable: false,
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: MobileScanner(
                onDetect: (capture) {
                  for (final barcode in capture.barcodes) {
                    final val = barcode.rawValue;
                    if (val != null && _handleCode(val)) {
                      break;
                    }
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 8,
                  onChanged: (_) {
                    if (_manualError != null) {
                      setState(() => _manualError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: l10n('qr.manual_hint'),
                    counterText: '',
                    filled: true,
                    fillColor: c.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  if (!_handleCode(_codeCtrl.text)) {
                    setState(() => _manualError = l10n('qr.invalid'));
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(72, 50),
                ),
                child: Text(l10n('common.ok')),
              ),
            ],
          ),
          ErrorText(_manualError),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class AddFriendSheet extends StatefulWidget {
  final FriendInvite invite;
  const AddFriendSheet({super.key, required this.invite});

  @override
  State<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends State<AddFriendSheet> {
  InvitePreview? _preview;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ApiClient.shared.previewInvite(widget.invite.code);
      if (mounted) {
        setState(() {
          _preview = p;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _add() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ApiClient.shared.addFriend(widget.invite.code);
      await AppStore.shared.refresh();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _loading
            ? const SizedBox(
                height: 140,
                child: Center(child: CircularProgressIndicator()),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_preview != null) ...[
                    Avatar(initial: _preview!.user.initial, size: 56),
                    const SizedBox(height: 12),
                    Text(
                      _preview!.user.name,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    Text(
                      '@${_preview!.user.handle}',
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                    const SizedBox(height: 16),
                    ErrorText(_error),
                    if (_error != null) const SizedBox(height: 8),
                    if (_preview!.status == 'self')
                      Text(l10n('qr.my_title'),
                          style: TextStyle(fontSize: 13, color: c.muted))
                    else if (_preview!.status == 'friend')
                      Text(l10n('profile.friends'),
                          style: TextStyle(fontSize: 13, color: c.green))
                    else if (_preview!.status == 'outgoing')
                      Text(l10n('requests.outgoing'),
                          style: TextStyle(fontSize: 13, color: c.muted))
                    else
                      PrimaryButton(
                        label: _preview!.status == 'incoming'
                            ? l10n('requests.accept')
                            : l10n('qr.add_friend'),
                        loading: _sending,
                        onPressed: _add,
                      ),
                  ] else
                    ErrorText(_error ?? l10n('qr.invalid')),
                  const SizedBox(height: 10),
                  SoftButton(
                    label: l10n('common.close'),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
      ),
    );
  }
}
