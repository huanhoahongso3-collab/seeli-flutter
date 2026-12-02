import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../core/api_client.dart';
import '../core/l10n.dart';
import 'theme.dart';

class GoogleMark extends StatelessWidget {
  final double size;
  const GoogleMark({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleMarkPainter(),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    final stroke = size.width * 0.18;
    final rect = Rect.fromCircle(center: c, radius: r);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -0.5, 1.5, false, p..color = const Color(0xFF4285F4));
    canvas.drawArc(rect, 1.0, 1.2, false, p..color = const Color(0xFF34A853));
    canvas.drawArc(rect, 2.2, 1.0, false, p..color = const Color(0xFFFBBC05));
    canvas.drawArc(rect, 3.2, 2.1, false, p..color = const Color(0xFFEA4335));

    canvas.drawLine(
      Offset(c.dx, c.dy),
      Offset(c.dx + r + stroke * 0.35, c.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SocialAuthHelper {
  static const _webClientId =
      '536205051202-hoqrg56kg6bocviliq0papvluo0a8ujn.apps.googleusercontent.com';

  static String _randomNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final rand = Random.secure();
    return List.generate(length, (_) => chars[rand.nextInt(chars.length)])
        .join();
  }

  static String _sha256(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static Future<AuthResponse?> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn(
      scopes: ['email', 'profile'],
      serverClientId: _webClientId,
    );
    await googleSignIn.signOut();
    final user = await googleSignIn.signIn();
    if (user == null) return null;
    final auth = await user.authentication;
    final idToken = auth.idToken;
    if (idToken == null) {
      throw const ApiException(400, 'Google sign-in missing ID token');
    }
    return ApiClient.shared.signInWithProvider(
      provider: 'google',
      idToken: idToken,
      nonce: '',
      name: user.displayName,
    );
  }

  static Future<AuthResponse?> signInWithApple() async {
    final rawNonce = _randomNonce();
    final nonce = _sha256(rawNonce);
    final AuthorizationCredentialAppleID cred;
    try {
      cred = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
    final idToken = cred.identityToken;
    if (idToken == null) {
      throw const ApiException(400, 'Apple sign-in missing identity token');
    }
    final fullName = [cred.givenName, cred.familyName]
        .where((s) => s != null && s.isNotEmpty)
        .join(' ');
    // Apple puts the hashed nonce in the token's `nonce` claim, and the API
    // compares that claim to this value as is (same as the native iOS app).
    return ApiClient.shared.signInWithProvider(
      provider: 'apple',
      idToken: idToken,
      nonce: nonce,
      name: fullName.isEmpty ? null : fullName,
      authorizationCode: cred.authorizationCode,
    );
  }

  static Future<String?> getAppleReauthCode() async {
    try {
      final cred = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email],
      );
      return cred.authorizationCode;
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}

class SocialButtons extends StatelessWidget {
  final bool loading;
  final VoidCallback onGoogle;
  final VoidCallback onApple;

  const SocialButtons({
    super.key,
    required this.loading,
    required this.onGoogle,
    required this.onApple,
  });

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return Column(
      children: [
        if (Platform.isIOS) ...[
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: loading ? null : onApple,
              icon: const Icon(Icons.apple, size: 22),
              label: Text(l10n('auth.apple')),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black,
                foregroundColor:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.black
                        : Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed: loading ? null : onGoogle,
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              foregroundColor: c.ink,
              side: BorderSide(color: c.line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const GoogleMark(size: 18),
                const SizedBox(width: 10),
                Text(
                  l10n('auth.google'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
