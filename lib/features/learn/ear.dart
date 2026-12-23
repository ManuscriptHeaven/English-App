/// Turns a recording of the child into text.
abstract class LearnEar {
  /// Gets ready in the background, so the first answer comes quickly.
  void wake();

  /// The words in the recording at [path], or null when this phone can not check speech.
  Future<String?> hear(String path);
}
