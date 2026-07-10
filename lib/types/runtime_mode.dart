/// Which experience the shell locked onto for this install.
///
/// - [portal] → returning user previously routed to the WebView.
/// - [arena]  → returning user previously routed to the native game.
/// - [fresh]  → first launch, decision pending.
enum RuntimeMode {
  portal,
  arena,
  fresh;

  static RuntimeMode restore(String? raw) {
    switch (raw) {
      case 'portal':
        return RuntimeMode.portal;
      case 'arena':
        return RuntimeMode.arena;
      default:
        return RuntimeMode.fresh;
    }
  }

  String stash() => name;
}
