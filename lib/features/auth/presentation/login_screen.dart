import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/failure_text.dart';
import '../../../core/l10n/strings.dart';
import 'auth_controller.dart';

/// صفحة واحدة، تابين: تسجيل جديد ودخول.
///
/// التسجيل: الاسم + الباسورد + الصف + نوع المدرسة، والسيرفر بيولّد رقم اللعبة
/// (عدّاد قصير: ١٠، ١١، ١٢ …) بيظهر للطالب مرة واحدة هنا، وبيبقى ظاهر بعد
/// كده في «أنا» باسم «رقمك في اللعبة».
/// الدخول: الاسم + رقم اللعبة + الباسورد.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // تسجيل جديد
  final _suName = TextEditingController();
  final _suPassword = TextEditingController();
  final _suPasswordAgain = TextEditingController();
  final _suForm = GlobalKey<FormState>();
  int _grade = 4;
  String _schoolType = 'government';
  bool _suBusy = false;
  String? _suError;

  // دخول
  final _inName = TextEditingController();
  final _inNo = TextEditingController();
  final _inPassword = TextEditingController();
  final _inForm = GlobalKey<FormState>();
  bool _inBusy = false;
  String? _inError;

  @override
  void dispose() {
    _suName.dispose();
    _suPassword.dispose();
    _suPasswordAgain.dispose();
    _inName.dispose();
    _inNo.dispose();
    _inPassword.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!(_suForm.currentState?.validate() ?? false)) return;
    setState(() {
      _suBusy = true;
      _suError = null;
    });
    await ref.read(authControllerProvider.notifier).signUp(
          name: _suName.text,
          password: _suPassword.text,
          grade: _grade,
          schoolType: _schoolType,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    setState(() {
      _suBusy = false;
      _suError = state.hasError ? failureText(state.error) : null;
    });

    final loginNo = state.valueOrNull?.loginNo;
    if (loginNo != null && mounted) {
      await _showLoginNo(loginNo);
    }
  }

  Future<void> _signIn() async {
    if (!(_inForm.currentState?.validate() ?? false)) return;
    setState(() {
      _inBusy = true;
      _inError = null;
    });
    await ref.read(authControllerProvider.notifier).signIn(
          name: _inName.text,
          loginNo: _inNo.text,
          password: _inPassword.text,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    setState(() {
      _inBusy = false;
      _inError = state.hasError ? failureText(state.error) : null;
    });
  }

  /// رقم اللعبة بيتعرض مرة واحدة بشكل واضح، وبعد كده بيفضل في «أنا».
  Future<void> _showLoginNo(String loginNo) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text(Strings.signUpNoTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              loginNo,
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 12),
            const Text(Strings.signUpNoNote),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: loginNo));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(Strings.signUpNoCopied)),
              );
            },
            child: const Text(Strings.signUpNoCopy),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(Strings.signUpNoDone),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(Strings.loginTitle),
          bottom: const TabBar(
            tabs: [
              Tab(text: Strings.loginTabSignUp),
              Tab(text: Strings.loginTabSignIn),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              // لو آخر مرة السيرفر رفض الجلسة، بنقول السبب صريح بدل ما
              // الطالب يفتكر إن النت هو المشكلة.
              if (ref.watch(sessionExpiredProvider))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    Strings.sessionExpired,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    _signUpTab(theme),
                    _signInTab(theme),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _signUpTab(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _suForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  Strings.signUpHint,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _suName,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(labelText: Strings.loginName),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? ' ' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _suPassword,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(labelText: Strings.loginPassword),
                  validator: (value) =>
                      (value ?? '').trim().length < 4 ? ' ' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _suPasswordAgain,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: Strings.loginPasswordAgain),
                  validator: (value) =>
                      (value ?? '').trim() != _suPassword.text.trim()
                          ? ' '
                          : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _grade,
                  decoration:
                      const InputDecoration(labelText: Strings.loginGrade),
                  items: [
                    for (var g = 1; g <= 6; g++)
                      DropdownMenuItem(
                          value: g, child: Text(Strings.gradeName(g))),
                  ],
                  onChanged: (value) =>
                      setState(() => _grade = value ?? _grade),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'government',
                        label: Text(Strings.loginSchoolGovernment)),
                    ButtonSegment(
                        value: 'languages',
                        label: Text(Strings.loginSchoolLanguages)),
                  ],
                  selected: {_schoolType},
                  onSelectionChanged: (value) =>
                      setState(() => _schoolType = value.first),
                ),
                if (_suError != null) ...[
                  const SizedBox(height: 16),
                  Text(_suError!,
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _suBusy ? null : _signUp,
                  child: _suBusy
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(Strings.signUpButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _signInTab(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _inForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  Strings.loginHint,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _inName,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(labelText: Strings.loginName),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? ' ' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _inNo,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  // أرقام بس: الرقم عدّاد قصير (١٠، ١١، ١٢ …) ومفيش حروف فيه.
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: Strings.loginNumber,
                    helperText: Strings.loginNoHint,
                    helperMaxLines: 2,
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? ' ' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _inPassword,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: Strings.loginPassword),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? ' ' : null,
                  onFieldSubmitted: (_) => _signIn(),
                ),
                if (_inError != null) ...[
                  const SizedBox(height: 16),
                  Text(_inError!,
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _inBusy ? null : _signIn,
                  child: _inBusy
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(Strings.loginButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
