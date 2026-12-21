/// The five states every character has art and an animation for.
enum CharacterMood { idle, happy, sad, thinking, celebrating }

extension CharacterMoodName on CharacterMood {
  /// The key used in `characters.json`, in the database and in asset filenames.
  String get key => name;
}

/// A character, entirely described by data.
///
/// Nothing about a character is written in Dart: the list comes from
/// `assets/content/characters.json` (or, once published, the content pack on
/// the server). Real art drops in by replacing the file at a path named here,
/// with no code change and no rebuild of anything but the assets.
class Character {
  const Character({
    required this.id,
    required this.name,
    required this.subject,
    required this.personality,
    required this.art,
    required this.animations,
  });

  final String id;
  final String name;

  /// Subject key this character belongs to, e.g. `english`.
  final String subject;

  /// One line of personality, shown under the character.
  final String personality;

  /// Still image per mood, as an asset path.
  final Map<CharacterMood, String> art;

  /// Optional animation file per mood (Lottie JSON). Missing entries fall back
  /// to the still image with a small built-in motion.
  final Map<CharacterMood, String?> animations;

  String artFor(CharacterMood mood) => art[mood] ?? art[CharacterMood.idle]!;

  /// وش الشخصية (أيقونة البروفايل) — ملف اسمه `avatar` في فولدرها.
  ///
  /// مش من الداتا عن قصد: الوش لازم يكون موجود لكل شخصية، ولو الداتا نسيته
  /// بنرجع للمسار المعروف بدل ما الأيقونة تختفي.
  String get avatarPath => 'assets/characters/$id/avatar.png';

  String? animationFor(CharacterMood mood) => animations[mood];

  /// مكان الرسم: فولدر اسمه هو id الشخصية، وجواه ملف لكل حالة.
  ///
  /// القاعدة دي بتتفرض هنا مش في الداتا، لأن الداتا بتيجي من السيرفر ولو
  /// اختلفت مع الفولدر اللي التطبيق شايبه، الرسم بيختفي من غير أي رسالة.
  /// اللي بناخده من المسار القديم هو الامتداد بس (jpg ولا png)، والباقي
  /// بنبنيه من الـid والحالة.
  static String artPath(String id, CharacterMood mood, String raw) {
    var ext = '.png';
    final dot = raw.lastIndexOf('.');
    if (dot >= 0 && dot > raw.lastIndexOf('/')) ext = raw.substring(dot);
    return 'assets/characters/$id/${mood.key}$ext';
  }

  factory Character.fromJson(Map<String, dynamic> json) {
    final art = <CharacterMood, String>{};
    final animations = <CharacterMood, String?>{};
    final rawArt = (json['art'] as Map?)?.cast<String, dynamic>() ?? {};
    final rawAnimations =
        (json['animations'] as Map?)?.cast<String, dynamic>() ?? {};
    final id = json['id'] as String;
    for (final mood in CharacterMood.values) {
      final still = rawArt[mood.key];
      if (still is String && still.isNotEmpty) {
        art[mood] = artPath(id, mood, still);
      }
      final animation = rawAnimations[mood.key];
      animations[mood] =
          animation is String && animation.isNotEmpty ? animation : null;
    }
    return Character(
      id: id,
      name: json['name'] as String,
      subject: json['subject'] as String? ?? 'general',
      personality: json['personality'] as String? ?? '',
      art: art,
      animations: animations,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subject': subject,
        'personality': personality,
        'art': art.map((key, value) => MapEntry(key.key, value)),
        'animations': animations.map((key, value) => MapEntry(key.key, value)),
      };
}
