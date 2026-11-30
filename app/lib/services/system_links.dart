import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Places outside the app a reader is sent to on purpose: a web page (where
/// to find DRM-free books, Google Play's payment settings) or Cloro's
/// notification settings. Asks MainActivity over `app.cloro/system`; each
/// returns false when nothing could open it (tests, other platforms).
class SystemLinks {
  SystemLinks._();

  static const channel = MethodChannel('app.cloro/system');

  /// Free, DRM-free books.
  static const gutenberg = 'https://www.gutenberg.org';
  static const standardEbooks = 'https://standardebooks.org';

  /// Google Play: the account's payment methods, and its subscriptions.
  static const playPayments = 'https://play.google.com/store/paymentmethods';
  static const playSubscriptions = 'https://play.google.com/store/account/subscriptions';

  static Future<bool> openUrl(String url) => _call('openUrl', url);

  static Future<bool> openNotificationSettings() => _call('notificationSettings');

  static Future<bool> _call(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<bool>(method, arguments) ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('System link $method unavailable: $e');
      return false;
    }
  }
}
