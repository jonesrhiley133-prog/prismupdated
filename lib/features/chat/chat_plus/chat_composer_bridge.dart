/// Lets chat tools (expressions, phrases) put text into a conversation's
/// composer. Text is only inserted into the draft — never sent.
abstract final class ComposerBridge {
  static final _inserters = <String, void Function(String)>{};

  static void register(String conversationId, void Function(String) f) =>
      _inserters[conversationId] = f;

  static void unregister(String conversationId, void Function(String) f) {
    if (identical(_inserters[conversationId], f)) {
      _inserters.remove(conversationId);
    }
  }

  /// Inserts [text] at the cursor. False when the composer isn't open.
  static bool insert(String conversationId, String text) {
    final f = _inserters[conversationId];
    if (f == null) return false;
    f(text);
    return true;
  }
}
