import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import 'subject_picker_card.dart';

/// زر «يلا نلعب» في الرئيسية: بيفتح شاشة المواد، زي اللعبة القديمة.
///
/// الرئيسية فيها نفس شبكة المواد، فالزر ده مش بيعرض حاجة جديدة — بيدّي
/// الطالب نفس الباب اللي اتعوّد عليه من غير ما يلف ويدوّر.
class PlayNowButton extends StatelessWidget {
  const PlayNowButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text(Strings.subjectsTitle)),
              body: const SingleChildScrollView(
                padding: EdgeInsets.only(bottom: 24),
                child: SubjectPickerCard(),
              ),
            ),
          ),
        ),
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text(Strings.playNow),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          // خط التطبيق نفسه: لو حطينا TextStyle من غير عيلة، الحروف العربية
          // بتطلع مربعات فاضية.
          textStyle: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
