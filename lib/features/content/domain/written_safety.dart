/// Whether a written question is safe to put in front of a child.
///
/// Emad's condition: a question whose answer could be marked wrong while being
/// right does not ship. So the gate asks the server's own question: *would the
/// server accept the plain way of writing this answer?* It never invents a
/// stricter rule of its own, because a stricter gate only hides questions that
/// are in fact fine.
///
/// To do that it repeats the fold that `v2.fold_written` performs, on both
/// sides, exactly: tashkeel and tatweel off, the article off each word (twice
/// for a double article), ؤ and ئ folded, ء dropped, apostrophes deleted,
/// a comma between digits treated as a thousands separator and any other comma
/// as a word break, and the two comparisons (spaces significant, and spaces
/// ignored).
///
/// [foldLetterForms] switches on the last step of the server fold from
/// migration 20261219001200 (أ إ آ as a bare alef, ة as ه, ى as ي). It stays
/// false until that migration is the one the server actually runs: a gate that
/// is more forgiving than the server would publish a question the server then
/// marks wrong, which is the one thing this file exists to prevent.
///
/// Two holds remain whatever the fold does, because no fold can fix them: an
/// answer of three words or more (too many ways to write it), and an answer of
/// a single letter when the book accepts nothing else.
library;

const String _tashkeel =
    '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0670\u0640';
const String _apostrophes = '\u0027\u2019\u2018';
const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const String _asciiDigits = '0123456789';

/// The letters the 01200 fold unifies, and what they become.
const String _letterForms = 'أإآٱىة';
const String _letterFormsPlain = 'اااايه';

/// The server's fold, in Dart, for one word.
String _foldWord(String word, {required bool foldLetterForms}) {
  var v = word;

  // The letters and the digits first, then the article: a child writes what
  // they hear, and taking the article off first would leave ألعابي folded to
  // العابي and a child's العابي folded to عابي, which never meet.
  for (var i = 0; i < _arabicDigits.length; i++) {
    v = v.replaceAll(_arabicDigits[i], _asciiDigits[i]);
  }
  v = v.replaceAll('ؤ', 'و');
  v = v.replaceAll('ئ', 'ي');
  v = v.replaceAll('ء', '');
  if (foldLetterForms) {
    for (var i = 0; i < _letterForms.length; i++) {
      v = v.replaceAll(_letterForms[i], _letterFormsPlain[i]);
    }
  }

  if (v.startsWith('الال')) {
    v = v.substring(4);
  } else if (v.startsWith('ال')) {
    v = v.substring(2);
  }
  return v;
}

/// The server's `v2.fold_written`, in Dart. `keepSpaces: false` is the second
/// comparison the server makes.
String foldWritten(
  String text, {
  required bool foldLetterForms,
  bool keepSpaces = true,
}) {
  final raw = text.trim();
  if (raw.isEmpty) return '';

  var work = raw;
  for (var i = 0; i < _tashkeel.length; i++) {
    work = work.replaceAll(_tashkeel[i], '');
  }
  for (var i = 0; i < _apostrophes.length; i++) {
    work = work.replaceAll(_apostrophes[i], '');
  }
  // A comma between two digits is a thousands separator, not a break.
  work = work.replaceAllMapped(
    RegExp(r'([0-9]),([0-9])'),
    (match) => '${match[1]}${match[2]}',
  );
  work = work.replaceAll('،', ' ').replaceAll(',', ' ');

  final words = work
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map((word) => _foldWord(word, foldLetterForms: foldLetterForms))
      .where((word) => word.isNotEmpty)
      .toList();

  final out = words.join(keepSpaces ? ' ' : '');
  return out.isEmpty ? raw : out;
}

/// Numbers written in words. A child may type the digit instead.
final RegExp _spelledNumber = RegExp(
  r'(^|\s)(واحد|واحدة|اثنان|اثنين|اثنتان|ثلاثة|ثلاث|أربعة|أربع|خمسة|خمس|ستة|ست|'
  r'سبعة|سبع|ثمانية|ثماني|تسعة|تسع|عشرة|عشر|عشرون|ثلاثون|أربعون|خمسون|ستون|'
  r'سبعون|ثمانون|تسعون|مئة|مائة|مئتان|ألف|الف|مليون|صفر)(\s|$)',
);

final RegExp _asciiDigit = RegExp(r'[0-9]');
final RegExp _arabicDigit = RegExp(r'[٠-٩]');

/// The reasons a written answer is held, in the order they are checked. Empty
/// means the question is safe to ask.
///
/// Three reasons, and no more. Everything the fold already handles — the
/// article, the hamza forms, tashkeel, tatweel, spacing, commas, apostrophes,
/// and (after migration 20261219001200) the letter forms — is not a reason to
/// hold a question: the server accepts those spellings, so a child who types
/// them is marked right.
List<String> writtenAnswerHolds(
  List<String> accepted, {
  bool foldLetterForms = false,
}) {
  if (accepted.isEmpty) return const ['no answer'];

  final answers = accepted.map((answer) => answer.trim()).toList();
  final folded = <String>{
    for (final answer in answers) ...[
      foldWritten(answer, foldLetterForms: foldLetterForms),
      foldWritten(answer, foldLetterForms: foldLetterForms, keepSpaces: false),
    ],
  };
  bool acceptedByServer(String typing) =>
      folded.contains(foldWritten(typing, foldLetterForms: foldLetterForms)) ||
      folded.contains(foldWritten(typing,
          foldLetterForms: foldLetterForms, keepSpaces: false));

  final holds = <String>{};
  for (final answer in answers) {
    if (answer.isEmpty) {
      holds.add('empty answer');
      continue;
    }
    // No fold can guess how a child writes a whole sentence.
    if (answer.split(RegExp(r'\s+')).length >= 3) {
      holds.add('three words or more');
    }
    // A single letter is only a risk when the book offers nothing else: if it
    // also lists the letter's name, either way of writing it is accepted.
    if (answer.runes.length < 2 && answers.length == 1) {
      holds.add('one letter, and nothing else accepted');
    }
    // The plain spelling of the letters: if the deployed fold does not unify
    // أ إ آ, ة and ى, a child writing the plain form is right and the server
    // rejects it. This hold disappears on its own once migration
    // 20261219001200 is the fold the server runs.
    var unified = answer;
    for (var i = 0; i < _letterForms.length; i++) {
      unified = unified.replaceAll(_letterForms[i], _letterFormsPlain[i]);
    }
    if (!acceptedByServer(unified)) {
      holds.add('a right spelling the server would reject');
    }

    // A digit in the other numeral system, or a number written in words, is not
    // a spelling variant: the child cannot know which one the book used.
    if (_asciiDigit.hasMatch(answer)) {
      final arabic = _swapDigits(answer, toArabic: true);
      if (!acceptedByServer(arabic)) holds.add('a digit, and the other numeral system is not accepted');
    }
    if (_arabicDigit.hasMatch(answer)) {
      final ascii = _swapDigits(answer, toArabic: false);
      if (!acceptedByServer(ascii)) holds.add('a digit, and the other numeral system is not accepted');
    }
    if (_spelledNumber.hasMatch(answer) &&
        !RegExp(r'[0-9٠-٩]').hasMatch(answers.join(' '))) {
      holds.add('a number in words with no digit accepted');
    }
  }
  return holds.toList();
}

String _swapDigits(String text, {required bool toArabic}) {
  var out = text;
  for (var i = 0; i < _asciiDigits.length; i++) {
    out = toArabic
        ? out.replaceAll(_asciiDigits[i], _arabicDigits[i])
        : out.replaceAll(_arabicDigits[i], _asciiDigits[i]);
  }
  return out;
}

/// True when nothing above is wrong with any of the accepted answers.
bool writtenAnswerIsSafe(
  List<String> accepted, {
  bool foldLetterForms = false,
}) =>
    writtenAnswerHolds(accepted, foldLetterForms: foldLetterForms).isEmpty;
