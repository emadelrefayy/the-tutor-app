import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/domain/subject_catalog.dart';
import '../../school/presentation/school_type_controller.dart';

import '../../../core/l10n/strings.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../domain/character.dart';
import 'character_view.dart';
import 'characters_controller.dart';
import 'characters_screen.dart';

/// كارت الشخصيات في الرئيسية: الشخصيات واقفة، كل واحدة باسمها ومادتها.
///
/// The old game showed the four characters standing on its home page. The art
/// is data (a file per mood); until a file is dropped in, the card shows the
/// name and the subject instead of a broken picture.
///
/// **الترتيب مقصود** (طلب عماد): سليم الأول، ويحيى واقف جنبه على طول. لبس
/// سليم التاني (الأزهر) مش شخصية لوحده — بقى سلايد في كاروسيل بسهم شمال على
/// صورة سليم، فمفيش اتنين «سليم» واقفين جنب بعض.
class CharactersStripCard extends ConsumerStatefulWidget {
  const CharactersStripCard({super.key, this.maxSlots = 4});

  /// كام خانة تظهر في الصف. الافتراضي ٤ (وسلايد اللبس معاهم بالسهم).
  /// لو الرقم ٥ أو أكتر، لبس الأزهر بياخد خانته لوحده والسهم بيتشال.
  final int maxSlots;

  @override
  ConsumerState<CharactersStripCard> createState() => _CharactersStripCardState();
}

class _CharactersStripCardState extends ConsumerState<CharactersStripCard> {
  /// أي لبس من لبس سليم معروض دلوقتي: 0 = لبس المدرسة، 1 = لبس الأزهر.
  int _outfit = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final characters = ref.watch(charactersProvider).valueOrNull ?? const [];
    // أسماء المواد بالعربي من البنك. «general» مش اسم مادة، فمابنعرضهاش.
    final subjects =
        ref.watch(schoolPackProvider).valueOrNull?.subjects ?? const [];
    // الاسم من الكتالوج (وهو بيتبع نوع المدرسة)، والسيرفر بديل للمواد الجديدة.
    // «general» مش مادة، فبيرجع فاضي والشيب مش بيتعرض.
    String nameOf(String id) {
      String? fromServer;
      for (final subject in subjects) {
        if (subject.id == id) fromServer = subject.name;
      }
      if (!subjectCatalog.containsKey(id) && (fromServer ?? '').isEmpty) {
        return '';
      }
      return subjectName(id, ref.watch(schoolTypeProvider), fallback: fromServer);
    }

    if (characters.isEmpty) return const SizedBox.shrink();

    final byId = <String, Character>{
      for (final character in characters) character.id: character,
    };
    final salim = byId['salim'];
    final azhar = byId['salim_azhar'];
    final yahya = byId['yahya'];
    // لبس سليم اللي بيتنقل بالسهم.
    final outfits = <Character>[
      if (salim != null) salim,
      if (azhar != null) azhar,
    ];

    // الترتيب: سليم بلبسه الحالي، وبعده يحيى على طول، وبعدهم الباقي بترتيب
    // الباكدج. اللبس التاني مش بياخد خانة لوحده.
    final fiveUp = widget.maxSlots >= 5 && azhar != null;
    final ordered = <Character>[
      if (outfits.isNotEmpty) outfits[fiveUp ? 0 : _outfit % outfits.length],
      if (yahya != null) yahya,
      for (final character in characters)
        if (character.id != 'salim' &&
            character.id != 'yahya' &&
            (fiveUp || character.id != 'salim_azhar'))
          character,
    ].take(widget.maxSlots).toList();
    // خمس خانات = شخصيات أصغر شوية عشان تعدّي في الصف.
    final figureSize = ordered.length >= 5 ? 56.0 : 74.0;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CharactersScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    Strings.charactersTitle,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (index, character) in ordered.indexed)
                    Expanded(
                      child: _Slot(
                        character: character,
                        subjectName: nameOf(character.subject),
                        size: figureSize,
                        // السهم على أول خانة بس (سليم)، وبيظهر لما يكون فيه
                        // لبس تاني مش واقف في الصف أصلًا.
                        onNextOutfit:
                            index == 0 && outfits.length > 1 && !fiveUp
                                ? () => setState(() => _outfit++)
                                : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خانة شخصية واحدة: الصورة، والاسم، والمادة. ولمّا يكون ليها لبس تاني
/// بيظهر سهم شمال صغير فوق الصورة بينقل اللبس.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.character,
    required this.subjectName,
    required this.size,
    this.onNextOutfit,
  });

  final Character character;
  final String subjectName;
  final double size;
  final VoidCallback? onNextOutfit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // الجسم كامل (من الراس للجزمة) زي ما هو، مش وش ولا نص جسم.
            CharacterView(
              character: character,
              mood: CharacterMood.idle,
              size: size,
            ),
            if (onNextOutfit != null)
              // السهم جوّه حدود الصورة: لو طلع بره الـStack الضغطة بتفوت
              // للكارت اللي بيفتح صفحة المدرسين بدل ما تقلب اللبس.
              PositionedDirectional(
                start: 0,
                bottom: 0,
                child: Semantics(
                  button: true,
                  label: 'اللبس التاني',
                  child: InkResponse(
                    onTap: onNextOutfit,
                    radius: 16,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.surfaceContainerHighest,
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 16,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          character.name,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subjectName.isNotEmpty)
          Text(
            subjectName,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
