/// The single place the app is pointed at a backend.
///
/// Fill in the two values below, or pass them at build time:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=eyJhbGci...
///
/// Nothing else in the app knows a project URL or a key. The anon key is
/// public by design: every table is protected by row level security and by
/// SECURITY DEFINER functions, never by the key being secret.
class AppConfig {
  const AppConfig._();

  // ===================== THE ONLY TWO VALUES =============================
  // Two values, and they are the only thing this app needs from a backend:
  //
  //   SUPABASE_URL       https://<project-ref>.supabase.co
  //   SUPABASE_ANON_KEY  the anon (publishable) key from the same project
  //
  // They ship with the app (the defaults below). A build can override them
  // with --dart-define, but a define that arrives empty is treated as "not
  // passed" and the default wins, so a CI build that passes empty values
  // still produces a working APK.
  // =======================================================================

  /// رقم النسخة اللي بيظهر في الإعدادات. لازم يفضل مطابق لـ`pubspec.yaml`.
  static const String appVersion = '0.3.7+10';

  /// Supabase project URL, e.g. https://abcdefghijkl.supabase.co
  ///
  /// The two values the code ships with. They are used whenever the build
  /// passes nothing usable, so an APK can never end up with no backend.
  static const String defaultUrl = 'https://igsypezujfzumipfncmy.supabase.co';
  static const String defaultAnonKey =
      'sb_publishable_OTYkL8ZByokGwjzF1XUS7g_QTtWEEcv';

  /// What the build passed in, if anything.
  ///
  /// A build that runs `--dart-define=SUPABASE_URL=""` still defines the name,
  /// and `String.fromEnvironment` then returns an empty string instead of the
  /// default. That is how a release APK ends up with no backend at all, which
  /// is why the values below go through [buildValueOr].
  static const String _urlFromBuild = String.fromEnvironment('SUPABASE_URL');
  static const String _keyFromBuild = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// A value that is present but empty (or only spaces) means "not passed", so
  /// the fallback wins. Kept public and pure so it can be tested directly.
  static String buildValueOr(String fromBuild, String fallback) {
    final value = fromBuild.trim();
    return value.isEmpty ? fallback : value;
  }

  /// Supabase project URL actually used by the app.
  static final String supabaseUrl = buildValueOr(_urlFromBuild, defaultUrl);

  /// Supabase anon (publishable) key actually used by the app.
  static final String supabaseAnonKey =
      buildValueOr(_keyFromBuild, defaultAnonKey);

  /// The database schema this version of the game lives in.
  ///
  /// The old game keeps running in `public` in the same project, so every table
  /// and function of this version sits in its own schema and the two never
  /// touch. The client sends this name on every request, which is how PostgREST
  /// knows which schema to look in. The schema must also be listed under the
  /// project's exposed schemas, or the server refuses the request.
  static const String dbSchema = String.fromEnvironment(
    'SUPABASE_SCHEMA',
    defaultValue: 'v2',
  );

  /// True once both values above are filled in.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Bumped when the bundled content pack format changes in a way that needs
  /// a new app build. The server refuses to hand a newer format to an older
  /// app, and the app keeps its cached pack until it can update.
  static const int contentSchemaVersion = 2;
}
