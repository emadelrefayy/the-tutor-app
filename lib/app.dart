import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/l10n/strings.dart';
import 'core/theme/app_theme.dart';
import 'core/errors/app_failure.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/school/presentation/school_type_controller.dart';
import 'features/school/presentation/school_type_screen.dart';

class ExamNightApp extends ConsumerWidget {
  const ExamNightApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // «تلقائي» بيتبع إعداد الموبايل، والطالب يقدر يثبّت لايت أو دارك.
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // The whole app reads right to left. Arabic text, Arabic numbers and
        // Arabic layout, on every screen, without repeating it per screen.
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const _AuthGate(),
    );
  }
}

/// Login, or the app. Nothing else decides this.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // جلسة على الموبايل بس السيرفر رافضها (توكن قديم/متلغي): بنخرج الطالب
    // لشاشة الدخول بدل ما كل شاشة تقوله «مش متصل» وهو مش عارف يعمل إيه.
    ref.listen(myAccountProvider, (previous, next) {
      final error = next.hasError ? next.error : null;
      if (error is AppFailure && error.code == FailureCode.unauthenticated) {
        ref.read(authControllerProvider.notifier).expireSession();
      }
    });

    final auth = ref.watch(authControllerProvider);
    final school = ref.watch(schoolTypeControllerProvider);
    return auth.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => const LoginScreen(),
      data: (session) {
        if (session == null) return const LoginScreen();
        // The school type changes what a subject is, so the app asks before it
        // shows any maths: a guess here would hand a child the wrong book.
        if (school.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (school.valueOrNull == null) return const SchoolTypeScreen();
        return const HomeScreen();
      },
    );
  }
}
