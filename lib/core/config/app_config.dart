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

  // ======================= PASTE HERE, NOTHING ELSE =======================
  // Two values, and they are the only thing this app needs from a backend:
  //
  //   SUPABASE_URL       https://<project-ref>.supabase.co
  //   SUPABASE_ANON_KEY  the anon (publishable) key from the same project
  //
  // Paste them into the two defaultValue strings below, or pass them with
  // --dart-define (the GitHub Action passes them from repository secrets).
  // While both are empty the app opens a "not configured" screen and touches
  // no network at all.
  // =======================================================================

  /// Supabase project URL, e.g. https://abcdefghijkl.supabase.co
  ///
  /// What the build passed in, if anything. An empty value means "not passed":
  /// a workflow that runs `--dart-define=SUPABASE_URL=""` still defines the
  /// name, and `String.fromEnvironment` then returns an empty string instead of
  /// the default, which would leave a release APK with no backend at all.
  static const String _urlFromBuild = String.fromEnvironment('SUPABASE_URL');
  static const String _keyFromBuild = String.fromEnvironment('SUPABASE_ANON_KEY');

  static const String supabaseUrl = _urlFromBuild != ''
      ? _urlFromBuild
      : 'https://igsypezujfzumipfncmy.supabase.co';

  /// Supabase anon (publishable) key.
  static const String supabaseAnonKey = _keyFromBuild != ''
      ? _keyFromBuild
      : 'sb_publishable_OTYkL8ZByokGwjzF1XUS7g_QTtWEEcv';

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
