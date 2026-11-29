import 'package:flutter/services.dart';

/// Saves a picture to the phone's gallery (Pictures/Cloro), for a shared
/// card kept to post later, or a transparent sticker laid over a photo in a
/// story. MainActivity's `app.cloro/gallery` channel; Android 10 and later
/// need no permission for it.
class Gallery {
  static const channel = MethodChannel('app.cloro/gallery');

  /// Saves [png] as [name]; true when it's in the gallery.
  static Future<bool> savePng(Uint8List png, String name) async {
    try {
      return await channel.invokeMethod<String>('savePng', {'bytes': png, 'name': name}) != null;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
