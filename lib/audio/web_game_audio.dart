abstract final class WebGameAudio {
  static Future<void> unlock() async {}
  static Future<void> play(
    String asset, {
    required double volume,
    bool? moveRight,
  }) async {}
  static Future<void> dispose() async {}
}
