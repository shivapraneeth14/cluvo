/// Maps a folder constant to the logical purpose the backend expects.
///
/// Folder constants stay as production paths (`chigzo/avatars`) so existing
/// call sites and tests remain readable. The server applies the environment
/// root (`chigzo/test` or `chigzo`), so the client cannot choose where an
/// asset lands.
String cloudinaryPurpose(String folder) {
  final purpose = folder.replaceFirst(RegExp(r'^chigzo/'), '').trim();
  if (purpose.isEmpty || RegExp(r'[^a-zA-Z0-9_/-]').hasMatch(purpose)) {
    throw Exception('Invalid upload folder.');
  }
  return purpose;
}
