import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/failure_text.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import 'auth_controller.dart';

/// The only way in: name, short number, PIN. One server call.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _pin = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await ref.read(authControllerProvider.notifier).signIn(
          name: _name.text,
          number: _number.text,
          pin: _pin.text,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    setState(() {
      _busy = false;
      _error = state.hasError ? failureText(state.error) : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الضغط المطوّل على النجمة بيفتح شاشة المدرّس. الطالب
                    // مش هيلاقيها بالصدفة، والمدرّس مش محتاج يدخل كطالب عشان
                    // يضيف أول طالب في الفصل — والشاشة نفسها مقفولة بالمفتاح،
                    // فمفيش حاجة تبان لحد معاهوش.
                    GestureDetector(
                      onLongPress: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DashboardScreen(),
                        ),
                      ),
                      child: Container(
                        height: 84,
                        width: 84,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppTheme.gold,
                          shape: BoxShape.circle,
                        ),
                        // أيقونة من التطبيق نفسه، مش حرف ★: الحرف ده مش في
                        // خط التطبيق، وبيطلع مربع فاضي على أي جهاز مالوش خط
                        // رموز. الأيقونة مضمونة على كل موبايل.
                        child: const Icon(
                          Icons.star_rounded,
                          size: 46,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      Strings.loginTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      Strings.loginHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration:
                          const InputDecoration(labelText: Strings.loginName),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? ' ' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _number,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration:
                          const InputDecoration(labelText: Strings.loginNumber),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? ' ' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _pin,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: Strings.loginPin,
                        helperText: Strings.loginFirstTime,
                        helperMaxLines: 3,
                      ),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? ' ' : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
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
        ),
      ),
    );
  }
}
