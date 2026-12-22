/// Every failure the app can show a person, in one place.
///
/// The server never sends English prose to the UI. It raises short codes
/// (`invalid_credentials`, `locked`, `not_configured`, ...) and the presentation
/// layer turns them into words in the reader's language.
enum FailureCode {
  notConfigured,
  network,
  invalidCredentials,
  locked,
  ambiguousIdentity,
  unauthenticated,
  notAllowed,
  rateLimited,
  // ---- تغيير الاسم ----
  /// أقل من ٣ حروف.
  nameTooShort,

  /// حروف/طول مش مسموح بيهم (أرقام بس، أو أطول من ٤٠).
  nameInvalid,

  /// الاسم ده موجود عند طالب تاني في نفس الصف.
  nameTaken,
  server,
  unknown,
}

class AppFailure implements Exception {
  const AppFailure(this.code, {this.detail});

  final FailureCode code;

  /// Server-side detail, for logs only. Never shown to a student.
  final String? detail;

  /// Maps a server error message to a code. The server messages are a closed
  /// set defined in the migrations.
  static AppFailure fromServer(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('invalid_credentials')) {
      return const AppFailure(FailureCode.invalidCredentials);
    }
    if (text.contains('locked')) return const AppFailure(FailureCode.locked);
    if (text.contains('ambiguous_identity')) {
      return const AppFailure(FailureCode.ambiguousIdentity);
    }
    if (text.contains('unauthenticated')) {
      return const AppFailure(FailureCode.unauthenticated);
    }
    if (text.contains('not_allowed')) {
      return const AppFailure(FailureCode.notAllowed);
    }
    if (text.contains('rate_limited')) {
      return const AppFailure(FailureCode.rateLimited);
    }
    if (text.contains('name_too_short')) {
      return const AppFailure(FailureCode.nameTooShort);
    }
    if (text.contains('name_needs_letters') || text.contains('name_too_long')) {
      return const AppFailure(FailureCode.nameInvalid);
    }
    if (text.contains('name_taken')) {
      return const AppFailure(FailureCode.nameTaken);
    }
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('connection') ||
        text.contains('timeout')) {
      return const AppFailure(FailureCode.network);
    }
    return AppFailure(FailureCode.server, detail: error.toString());
  }

  @override
  String toString() => 'AppFailure($code${detail == null ? '' : ': $detail'})';
}
