/// إعلان من المدرّس بيظهر في الرئيسية.
///
/// The old game downloaded one announcement (title, text, optional link). The
/// link is only ever opened when it is http or https, checked here as well as
/// on the server: a link that came from somewhere unexpected cannot open a
/// `javascript:` or `file:` URL in the phone's browser.
class Announcement {
  const Announcement({
    required this.title,
    this.body = '',
    this.link,
  });

  final String title;
  final String body;

  /// A link the student can open, or null.
  final String? link;

  /// The link, if it is a web link. Anything else is dropped.
  String? get safeLink {
    final value = link?.trim();
    if (value == null || value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return value;
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'body': body,
        if (link != null) 'link': link,
      };

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        link: json['link'] as String?,
      );
}
