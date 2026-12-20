/// Which school system the student is in.
///
/// It is the one answer that changes what a subject *is*: a government school
/// studies maths and science in Arabic, a language school studies them in
/// English. Everything else in the app is the same for both.
///
/// The choice is asked once, right after the first login, and can be changed
/// later from the "أنا" tab. It is kept on the device for now; the server does
/// not know about it yet, so a second phone asks again.
enum SchoolType {
  government(
    id: 'government',
    label: 'حكومة (عربي)',
    shortLabel: 'حكومة',
    detail: 'الرياضيات والعلوم بالعربي',
  ),
  language(
    id: 'language',
    label: 'لغات (إنجليزي)',
    shortLabel: 'لغات',
    detail: 'الرياضيات والعلوم بالإنجليزي',
  );

  const SchoolType({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.detail,
  });

  /// The value written to the device. Never the label: labels change, ids do
  /// not.
  final String id;

  /// What the button says.
  final String label;

  /// One word for a settings row.
  final String shortLabel;

  /// One line under the button, saying what the choice actually changes.
  final String detail;

  /// The subject ids this school type studies in a language of its own.
  ///
  /// Used by the content layer to know which banks are expected in which
  /// language. Right now the bank holds the Arabic ones only.
  List<String> get languageSubjects => const ['math', 'science'];

  static SchoolType? fromId(String? id) {
    for (final type in SchoolType.values) {
      if (type.id == id) return type;
    }
    return null;
  }
}
