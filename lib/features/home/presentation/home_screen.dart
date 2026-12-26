import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/domain/subject_catalog.dart';

import '../../../core/di/providers.dart';
import '../../balance/presentation/balance_card.dart';
import '../../balance/presentation/balance_controller.dart';
import '../../characters/presentation/characters_screen.dart';
import '../../characters/presentation/avatar_controller.dart';
import '../../characters/domain/character.dart';
import '../../characters/presentation/characters_controller.dart';
import '../../characters/presentation/student_avatar.dart';
import '../../content/domain/content_pack.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../content/presentation/content_status_card.dart';
import '../../goal/presentation/daily_goal_card.dart';
import '../../honour/presentation/honour_card.dart';
import '../../plan/presentation/study_plan_screen.dart';
import '../../ladder/presentation/ladder_screen.dart';
import '../../content/presentation/grade_screen.dart';
import '../../content/presentation/play_now_button.dart';
import '../../content/presentation/subject_picker_card.dart';
import '../../play/presentation/image_demo_button.dart';
import '../../play/presentation/quick_round_button.dart';
import '../../announcement/presentation/announcement_card.dart';
import '../../announcement/presentation/announcement_controller.dart';
import '../../honour/presentation/honour_controller.dart';
import '../../update/presentation/update_banner.dart';
import '../../update/presentation/update_controller.dart';
import '../../characters/presentation/characters_strip_card.dart';
import 'invite_card.dart';
import '../../daily/presentation/daily_challenge_card.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../stats/presentation/home_stats_card.dart';
import '../../report/presentation/report_screen.dart';
import '../../school/presentation/school_type_controller.dart';
import '../../school/presentation/school_type_screen.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../session/presentation/session_screens.dart';
import '../../presence/presentation/presence_card.dart';
import '../../presence/presentation/presence_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/l10n/failure_text.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/badge_icon.dart';

/// The shell the game screens will live inside.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// التطبيق رجع من الخلفية: الإعلان والتكريم ومين أونلاين بيتغيّروا على
  /// السيرفر في أي وقت، فبنقراهم من جديد بدل ما الطالب يقفل اللعبة ويفتحها
  /// عشان يشوف إعلان المدرّس.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref.invalidate(announcementProvider);
    ref.invalidate(honourBoardProvider);
    ref.invalidate(myHonourProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Watching presence here keeps the channel open while the app is on screen.
    ref.watch(presenceProvider);

    // المحتوى بينزل لوحده أول ما الطالب يفتح اللعبة: مش لازم يدوس زرار.
    // النداء محفوظ في البروفايدر، فمش بيتكرر مع كل بناء للشاشة.
    ref.watch(contentRefreshProvider);

    // فحص صامت للتحديث: مرة كل ٢٤ ساعة. لو مفيش نت بيسكت خالص، ولو فيه نسخة
    // جديدة بيظهر شريط في الرئيسية.
    ref.watch(silentUpdateCheckProvider);

    final pages = [
      const _PlayTab(),
      const LeaderboardScreen(),
      // مكان التاب القديم بقى «سيشن»: نفس المكان، وبيفتح فلوس إنشاء/دخول
      // سيشن بكود. شاشة المدرسين بقت بتتفتح من كارت الرئيسية بس.
      const SessionScreen(),
      const _MeTab(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: BadgeIcon(
                glyph: BadgeGlyph.play, size: 26, tint: _playTint),
            selectedIcon: BadgeIcon(
                glyph: BadgeGlyph.play, size: 30, tint: _playTint),
            label: Strings.tabPlay,
          ),
          // الأربعة من نفس العيلة، وكل واحد بلونه: أزرق للّعب، ذهبي للترتيب،
          // تركواز للمدرّسين، مرجاني لـ«أنت».
          NavigationDestination(
            icon: BadgeIcon(
                glyph: BadgeGlyph.leaderboard, size: 26, tint: _boardTint),
            selectedIcon: BadgeIcon(
                glyph: BadgeGlyph.leaderboard, size: 30, tint: _boardTint),
            label: Strings.tabBoard,
          ),
          NavigationDestination(
            icon: BadgeIcon(
                glyph: BadgeGlyph.session, size: 26, tint: _sessionTint),
            selectedIcon: BadgeIcon(
                glyph: BadgeGlyph.session, size: 30, tint: _sessionTint),
            label: Strings.tabSession,
          ),
          NavigationDestination(
            icon:
                BadgeIcon(glyph: BadgeGlyph.me, size: 26, tint: _meTint),
            selectedIcon:
                BadgeIcon(glyph: BadgeGlyph.me, size: 30, tint: _meTint),
            label: Strings.tabMe,
          ),
        ],
      ),
    );
  }
}

// ألوان أيقونات الشريط السفلي — من بالِت اللعبة، وكلها واضحة فاتح وغامق.
const Color _playTint = Color(0xFF2E7DF6);
const Color _boardTint = Color(0xFFE9A227);
// لون زرار السيشن في الشريط — أخضر مزرق، مقروء فاتح وغامق.
const Color _sessionTint = Color(0xFF17A398);
const Color _meTint = Color(0xFFE4572E);

/// هيدر الرئيسية: وش الطالب، واسمه، وسنه الدراسي وترمه، ونقطه، وحالة الاتصال.
///
/// الوش من الشخصية اللي الطالب اختارها (`StudentAvatar`)، والضغط عليه بيفتح
/// شاشة الشخصيات عشان يغيّرها. الأرقام كلها من نفس المصادر اللي الكروت
/// بتقرا منها، فمفيش رقم بيتحسب مرتين بطريقتين.
class _AccountHeader extends ConsumerWidget {
  const _AccountHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(currentSessionProvider);
    final balance = ref.watch(balanceControllerProvider);
    final grade = session?.grade;

    // الهيدر من ناحيتين: يمين الشاشة هوية الطالب (زرار الإعدادات، ووشه،
    // واسمه وصفه ورصيده)، وشمال الشاشة البراند (لوجو البروفيسور + «ذا تيوتور»).
    // الترتيب ده مقصود: في العربي أول عنصر في الـRow بيقعد على اليمين.
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Row(
        children: [
          _SettingsButton(),
          const SizedBox(width: 2),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CharactersScreen()),
            ),
            child: const StudentAvatar(size: 46, showName: false),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${Strings.greeting} ${session?.displayName ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (grade != null) Strings.gradeName(grade),
                    '${balance?.balance ?? 0} ${Strings.moneyUnit}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const _BrandLockup(),
        ],
      ),
    );
  }
}

/// البراند في شمال الهيدر: لوجو البروفيسور من غير خلفية + «ذا تيوتور».
class _BrandLockup extends StatelessWidget {
  const _BrandLockup();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // إطار دايرة نضيف (من غير ظل ولا بوردر): في الدارك بياخد لون من
        // الثيم بدل الأبيض الساطع، وفي اللايت بيدوب في الصفحة.
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : Colors.white,
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(3),
          child: Image.asset(
            'assets/icon/game_512.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            semanticLabel: Strings.brandName,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          Strings.brandName,
          style: TextStyle(
            fontFamily: AppTheme.headingFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppTheme.brandGold(theme.brightness),
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

class _PlayTab extends ConsumerWidget {
  const _PlayTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 84,
        titleSpacing: 12,
        // الهيدر كله: براند اللعبة شمال، وهوية الطالب يمين.
        automaticallyImplyLeading: false,
        title: const _AccountHeader(),
      ),
      // سحب لتحت = قراءة الإعلان والتكريم ومين أونلاين من جديد. أسرع من إن
      // الطالب يقفل اللعبة ويفتحها عشان يشوف إعلان جديد.
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(announcementProvider);
          ref.invalidate(honourBoardProvider);
          ref.invalidate(myHonourProvider);
          ref.invalidate(presenceProvider);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        },
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        // الترتيب اللي عماد طلبه (٢٣ ديسمبر ٢٠٢٦)، من فوق لتحت:
        //   الهيدر (فوق في الـAppBar) ← جدول المذاكرة ← الإعلان ← التكريم ←
        //   مين معاك ← هدف النهارده ← الحصالة ← مدرسين اللعبة ← رابط التحميل ←
        //   السيشن ← تحدي اليوم ← السلم ← الجولة السريعة ← ديمو الصور ←
        //   يلا نلعب.
        //
        // شريط التحديث فوقهم كلهم لأنه إشعار نظام نادر، وكارت المحتوى
        // والإحصائيات وقائمة المواد بعدهم في الآخر — دول تفاصيل مش قرارات.
        children: [
          const UpdateBanner(),
          const _StudyPlanButton(),
          const SizedBox(height: 12),
          const AnnouncementCard(),
          const HonourCard(),
          const PresenceCard(),
          const SizedBox(height: 12),
          const DailyGoalCard(),
          const SizedBox(height: 12),
          const BalanceCard(),
          const SizedBox(height: 12),
          const CharactersStripCard(),
          const SizedBox(height: 12),
          const InviteCard(downloadUrl: Strings.downloadUrl),
          const SizedBox(height: 12),
          const _SessionButton(),
          const SizedBox(height: 12),
          const DailyChallengeCard(),
          const SizedBox(height: 12),
          const _LadderButton(),
          const SizedBox(height: 12),
          const QuickRoundButton(),
          const ImageDemoButton(),
          const SizedBox(height: 16),
          const PlayNowButton(),
          const SizedBox(height: 16),
          const HomeStatsCard(),
          const SizedBox(height: 16),
          const ContentStatusCard(),
          const SubjectPickerCard(),
          const SizedBox(height: 12),
          // فوتر الرئيسية: «Developer» بلون النص الثانوي + لوك-أب هيرو سمارت
          // الذهبي (فيه رأس الأسد والكلمة، من غير دايرة) بارتفاع ٣٤px، سطر
          // واحد سنتر تحت خالص (اختيار عماد، ٢٦ ديسمبر ٢٠٢٦).
          // اللوك-أب ليه نسبة عرض/ارتفاع ثابتة، فبنحدد الارتفاع بس.
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    Strings.footerCredit,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Image.asset(
                    // الفاتح والغامق ليهم أصلين: الوضع الغامق خطه أتخن
                    // (٠.٥px) عشان يبان على #1B2026، والفاتح أخف (٠.٢٥px).
                    theme.brightness == Brightness.dark
                        ? Strings.footerLogoDark
                        : Strings.footerLogoLight,
                    height: 34,
                    filterQuality: FilterQuality.medium,
                  ),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

/// «السلم»: the run with eleven levels and a 500 at the top.
///
/// It sits beside the quick round because it is the other way to play: the
/// quick round is "ten questions", the ladder is "climb until you slip".
/// زرار الإعدادات في هيدر الرئيسية، وعليه شارة عدد الأخطاء المحفوظة.
class _SettingsButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mistakes = ref.watch(mistakeStoreProvider).read().length;
    return IconButton(
      tooltip: Strings.settingsTitle,
      icon: Badge(
        isLabelVisible: mistakes > 0,
        label: Text('$mistakes'),
        child: const BadgeIcon(glyph: BadgeGlyph.settings, size: 30),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
      ),
    );
  }
}

/// زرار «السيشن»: اللعب الجماعي بكود واحد في نفس الوقت.
class _SessionButton extends StatelessWidget {
  const _SessionButton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.tertiaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SessionScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.groups_rounded, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('السيشن', style: theme.textTheme.titleMedium),
                    Text(
                      'العب مع أصحابك بكود واحد',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left),
            ],
          ),
        ),
      ),
    );
  }
}

class _LadderButton extends StatelessWidget {
  const _LadderButton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LadderScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.stairs_rounded, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Strings.ladderTitle,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      Strings.ladderButtonNote,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// The student's school year, at the top of the play page.
///
/// زرار «جدول المذاكرة» — حلّ مكان زرار السنة الدراسية في أول الرئيسية.
///
/// صغير زي الزرار القديم بالظبط، لكنه بيفتح جدول المذاكرة: الوصف، وضبط
/// الفيتشر (أوقات المذاكرة، والتنبيه، والمسح). السنة الدراسية نفسها بقت في
/// الهيدر جنب الاسم، فمش محتاجة زرار تاني في وش الصفحة.
class _StudyPlanButton extends StatelessWidget {
  const _StudyPlanButton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Material(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const StudyPlanScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_note_rounded,
                    size: 18, color: theme.colorScheme.onSecondaryContainer),
                const SizedBox(width: 8),
                Text(
                  Strings.studyPlanButton,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right,
                    size: 18, color: theme.colorScheme.onSecondaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «صورتي»: اختيار شخصية الطالب من جوه «أنا».
///
/// نفس الشخصيات اللي في تاب الشخصيات ونفس الحفظ (`avatarProvider`)، بس
/// متجمّعة هنا في مكان واحد واضح إنها صورة الطالب، جنب بياناته.
class _MyPictureCard extends ConsumerWidget {
  const _MyPictureCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final characters = ref.watch(charactersProvider).valueOrNull ?? const [];
    if (characters.isEmpty) return const SizedBox.shrink();
    final chosen = ref.watch(avatarProvider);
    final current = chosen ?? characters.first.id;
    // فيه أكتر من شخصية بنفس الاسم (سليم عربي وسليم أزهري)، فبنكتب المادة
    // تحت الاسم عشان الطالب يفرّق بينهم.
    final subjects = ref.watch(contentPackProvider).valueOrNull?.subjects ??
        const <Subject>[];
    String nameOf(String id) {
      String? fromServer;
      for (final s in subjects) {
        if (s.id == id) fromServer = s.name;
      }
      if (!subjectCatalog.containsKey(id) && (fromServer ?? '').isEmpty) {
        return '';
      }
      return subjectName(id, ref.watch(schoolTypeProvider), fallback: fromServer);
    }

    final nameCount = <String, int>{};
    for (final c in characters) {
      nameCount[c.name] = (nameCount[c.name] ?? 0) + 1;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.face_rounded, size: 22),
                const SizedBox(width: 8),
                Text(
                  'صورتي',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'دي الصورة اللي بتظهر في الهيدر وفي النتيجة. اختار الشخصية اللي تحبها.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final c in characters)
                  _PictureChoice(
                    character: c,
                    selected: c.id == current,
                    subtitle: (nameCount[c.name] ?? 0) > 1
                        ? nameOf(c.subject)
                        : null,
                    onTap: () => ref.read(avatarProvider.notifier).choose(c.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// شخصية واحدة في «صورتي»: دايرتها، واسمها تحتها، وحلقة على المختارة.
class _PictureChoice extends StatelessWidget {
  const _PictureChoice({
    required this.character,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final Character character;
  final bool selected;
  final VoidCallback onTap;

  /// سطر صغير تحت الاسم لما يكون فيه اسمين متكررين.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color:
                      selected ? theme.colorScheme.primary : Colors.transparent,
                  width: 3,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  character.avatarPath,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(
                      Icons.person,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              character.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected ? theme.colorScheme.primary : null,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// «بيانات الدخول»: كل اللي الطالب محتاجه عشان يرجع لحسابه من أي جهاز.
///
/// رقم اللعبة بييجي من `my_account` (السيرفر بيفكّه من التشفير لصاحب الحساب
/// بس). لو الشبكة قطعت، بنعرض الرقم اللي محفوظ مع الجلسة.
class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(currentSessionProvider);
    final account = ref.watch(myAccountProvider).valueOrNull;

    final name = account?.displayName ?? session?.displayName ?? '';
    final grade = account?.grade ?? session?.grade;
    final loginNo = account?.loginNo ?? session?.loginNo;
    final school = account?.schoolTypeLabel;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.badge_outlined, size: 22),
                const SizedBox(width: 8),
                Text(
                  Strings.accountTitle,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _AccountLine(label: 'الاسم', value: name),
            _AccountLine(
              label: Strings.loginNumber,
              value: loginNo ?? '—',
              copyable: loginNo != null,
              onCopy: loginNo == null
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: loginNo));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text(Strings.signUpNoCopied)),
                      );
                    },
            ),
            if (grade != null)
              _AccountLine(label: 'الصف', value: Strings.gradeName(grade)),
            if (school != null)
              _AccountLine(label: 'نوع المدرسة', value: school),
            const SizedBox(height: 4),
            // زرارين جنب بعض: تغيير الاسم وتغيير الباسورد.
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => _changeName(context, ref),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text(Strings.accountName),
                ),
                TextButton.icon(
                  onPressed: () => _changePassword(context, ref),
                  icon: const Icon(Icons.lock_reset_rounded),
                  label: const Text(Strings.accountPassword),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
  }

  Future<void> _changeName(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _ChangeNameDialog(),
    );
  }
}

/// نافذة تغيير الاسم: الاسم الحالي فوق، والجديد في خانة، وتحته تنبيه إن
/// الاسم ده هو نفسه اللي بيدخل بيه مع رقمه.
///
/// الودجت لوحده عشان يملك الـcontroller ويصرّفه في وقته.
class _ChangeNameDialog extends ConsumerStatefulWidget {
  const _ChangeNameDialog();

  @override
  ConsumerState<_ChangeNameDialog> createState() => _ChangeNameDialogState();
}

class _ChangeNameDialogState extends ConsumerState<_ChangeNameDialog> {
  final _name = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(currentSessionProvider)?.displayName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).rename(_name.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(Strings.accountNameChanged)),
      );
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (failure.code) {
          FailureCode.nameTooShort => Strings.accountNameShort,
          FailureCode.nameTaken => Strings.accountNameTaken,
          FailureCode.nameInvalid => Strings.accountNameLetters,
          _ => failureText(failure),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = ref.watch(currentSessionProvider)?.displayName ?? '';
    return AlertDialog(
      title: const Text(Strings.accountName),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${Strings.accountNameCurrent}: $current',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: Strings.accountNameNew,
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 3) return Strings.accountNameShort;
                  if (text.length > 40) return Strings.accountNameLong;
                  return null;
                },
                onFieldSubmitted: (_) => _busy ? null : _save(),
              ),
              const SizedBox(height: 10),
              Text(
                Strings.accountNameNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text(Strings.accountSave),
        ),
      ],
    );
  }
}

/// نافذة تغيير الباسورد: القديم لازم يطابق، والجديد ٤ حروف على الأقل.
///
/// ودجت لوحده عشان يملك الـcontrollers ويصرفها في وقته، مش بعد ما النافذة
/// تتقفل ولسه بتترسم.
class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = ref.read(currentSessionProvider);
    try {
      await ref.read(authRepositoryProvider).changePassword(
            token: session?.token ?? '',
            oldPassword: _old.text,
            newPassword: _new.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(Strings.accountPasswordChanged)),
      );
    } on AppFailure catch (failure) {
      setState(() {
        _busy = false;
        _error = failure.code == FailureCode.invalidCredentials
            ? Strings.accountPasswordWrong
            : failureText(failure);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text(Strings.accountPassword),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _old,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: Strings.accountOldPassword),
                validator: (v) => (v ?? '').trim().isEmpty ? ' ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _new,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: Strings.accountNewPassword),
                validator: (v) => (v ?? '').trim().length < 4 ? ' ' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text(Strings.accountSave),
        ),
      ],
    );
  }
}

/// سطر في كارت بيانات الدخول: عنوان صغير وقيمة، والقيمة تتنسخ لو ليها.
class _AccountLine extends StatelessWidget {
  const _AccountLine({
    required this.label,
    required this.value,
    this.copyable = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool copyable;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1),
            ),
          ),
          if (copyable)
            IconButton(
              tooltip: Strings.signUpNoCopy,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 20),
            ),
        ],
      ),
    );
  }
}

class _MeTab extends ConsumerWidget {
  const _MeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final school = ref.watch(schoolTypeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.tabMe)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              // وش الشخصية اللي الطالب اختارها، مش أيقونة ثابتة.
              leading: const StudentAvatar(size: 44, showName: false),
              title: Text(session?.displayName ?? ''),
              subtitle: Text(Strings.gradeName(session?.grade ?? 1)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GradeScreen()),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // «بيانات الدخول»: الاسم ورقم اللعبة والصف ونوع المدرسة، وتغيير الباسورد.
          const _AccountCard(),
          const SizedBox(height: 12),
          // «صورتي»: الطالب يختار شخصيته من هنا، مش بس من تاب الشخصيات.
          const _MyPictureCard(),
          const SizedBox(height: 12),
          // تقرير الأداء: مكانه الطبيعي في «أنا»، زي ما كان في القديمة من الإعدادات.
          ListTile(
            leading: const Icon(Icons.insights_rounded),
            title: const Text(Strings.reportTitle),
            subtitle: const Text(Strings.reportSubjects),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReportScreen()),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.translate_rounded),
            title: const Text('نوع المدرسة'),
            subtitle: Text(school?.detail ?? 'لسه ما اخترتش'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(school?.shortLabel ?? '',
                    style: theme.textTheme.labelLarge),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SchoolTypeScreen(canGoBack: true),
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () async {
              // A classroom phone is shared: the next child answers for
              // themselves rather than inheriting this one's school type.
              await ref.read(schoolTypeControllerProvider.notifier).forget();
              await ref.read(authControllerProvider.notifier).signOut();
            },
            child: Text(
              'خروج',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
