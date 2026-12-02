import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'l10n.dart';

class PhotoPrep {
  /// Decodes, bakes EXIF orientation, resizes max dimension to 1600px, and encodes JPEG at 80%.
  static Uint8List jpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    final oriented = img.bakeOrientation(decoded);
    const maxDim = 1600;
    img.Image resized = oriented;
    if (oriented.width > maxDim || oriented.height > maxDim) {
      if (oriented.width >= oriented.height) {
        resized = img.copyResize(oriented, width: maxDim);
      } else {
        resized = img.copyResize(oriented, height: maxDim);
      }
    }
    return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
  }
}

class PlaceholderPhoto {
  /// Procedural warm landscape JPEG for simulators/emulators without a physical camera.
  static Uint8List make({int width = 1200, int height = 1600}) {
    final image = img.Image(width: width, height: height);
    for (int y = 0; y < height; y++) {
      final t = y / height;
      final r = (242 - t * 90).round().clamp(0, 255);
      final g = (232 - t * 65).round().clamp(0, 255);
      final b = (205 - t * 95).round().clamp(0, 255);
      for (int x = 0; x < width; x++) {
        final wave = math.sin(x * 0.005) * 40 + height * 0.65;
        if (y > wave) {
          image.setPixelRgba(x, y, 95, 107, 78, 255); // seeliGreen hill
        } else {
          image.setPixelRgba(x, y, r, g, b, 255);
        }
      }
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: 85));
  }
}

class LocationService {
  static Future<String?> currentPlaceName() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 6),
        ),
      );
      final placemarks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final parts = <String>[
        if ((p.subLocality ?? '').isNotEmpty) p.subLocality!,
        if ((p.locality ?? '').isNotEmpty) p.locality!,
        if ((p.administrativeArea ?? '').isNotEmpty) p.administrativeArea!,
      ];
      if (parts.isEmpty) return p.country;
      return parts.take(2).join(', ');
    } catch (_) {
      return null;
    }
  }
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> init({
    void Function(String? payload)? onSelectNotification,
  }) async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@drawable/ic_stat_eye');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (resp) {
        onSelectNotification?.call(resp.payload);
      },
    );
    _initialized = true;

    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        onSelectNotification?.call(launch!.notificationResponse?.payload);
      }
    } catch (_) {}

    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          'reunion',
          'Reunion',
          description: 'When your sleeping photos come back',
          importance: Importance.defaultImportance,
        ),
      );
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          'friends',
          'Friends',
          description: 'Friend posts and comments',
          importance: Importance.high,
        ),
      );
    }
  }

  static Future<void> cancelAll() async {
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  static Future<void> requestPermission() async {
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    } else if (Platform.isIOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await iosImpl?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  static Future<void> scheduleReunion(String momentId, DateTime revealAt) async {
    if (!_initialized) return;
    final now = DateTime.now().toUtc();
    if (!revealAt.toUtc().isAfter(now)) return;
    final id = momentId.hashCode & 0x7fffffff;
    final scheduled = tz.TZDateTime.from(revealAt.toUtc(), tz.UTC);
    try {
      await _plugin.zonedSchedule(
        id,
        'SEELI',
        l10n('notify.reunion.body'),
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'reunion',
            'Reunion',
            icon: '@drawable/ic_stat_eye',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'seeli://reunion',
      );
    } catch (_) {}
  }

  static Future<void> showLocal({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_initialized) return;
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'friends',
          'Friends',
          icon: '@drawable/ic_stat_eye',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}

class ScreenshotShield {
  static const _channel = MethodChannel('com.tunnaduong.seeli/security');

  static Future<void> setSecure(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('setSecure', {'enabled': enabled});
    } catch (_) {}
  }
}
