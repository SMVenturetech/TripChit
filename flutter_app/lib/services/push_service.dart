import 'package:flutter/foundation.dart';
import 'api_client.dart';

/// Abstraction for FCM push notification registration.
/// Registers a device token with `/api/auth/device-token` so the Cloudflare
/// weekly unpaid reminder Cron and payment-verification hooks can reach this device.
/// When `firebase_messaging` + `google-services.json` are wired into the release build,
/// pass the real FCM token into [registerToken].
class PushService {
  Future<void> registerToken(ApiClient client, String token) async {
    if (token.trim().isEmpty) return;
    try {
      await client.post('/api/auth/device-token', {
        'token': token.trim(),
        'platform': defaultTargetPlatform.name,
      });
    } catch (e) {
      debugPrint('PushService token registration skipped: $e');
    }
  }
}
