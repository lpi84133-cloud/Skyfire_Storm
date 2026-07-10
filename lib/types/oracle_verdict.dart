/// Parsed response from the config gate.
///
/// Wire format from the backend is `{ ok, url, expires, message }`; the
/// fields are renamed here but the JSON keys are mapped verbatim so the
/// backend contract is preserved.
class OracleVerdict {
  const OracleVerdict({
    required this.granted,
    this.portalLink,
    this.notice,
    this.livesUntil,
  });

  /// Backend `ok` — true means show the WebView with [portalLink].
  final bool granted;

  /// Backend `url` — content URL.
  final String? portalLink;

  /// Backend `message` — diagnostic note.
  final String? notice;

  /// Backend `expires` — unix seconds after which [portalLink] should refresh.
  final int? livesUntil;

  factory OracleVerdict.parse(Map<String, dynamic> map) {
    return OracleVerdict(
      granted: map['ok'] as bool? ?? false,
      portalLink: map['url'] as String?,
      notice: map['message'] as String?,
      livesUntil: map['expires'] as int?,
    );
  }

  factory OracleVerdict.reject(String notice) =>
      OracleVerdict(granted: false, notice: notice);

  bool get hasLink => portalLink != null && portalLink!.isNotEmpty;
}
