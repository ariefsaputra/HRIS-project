import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../models/login_request.dart';
import '../providers/auth_providers.dart';
import '../providers/auth_state.dart';
import '../../tenant/providers/tenant_providers.dart';
import 'forgot_password_screen.dart';
import 'widgets/login_header.dart';
import 'widgets/login_form.dart';
import 'widgets/login_footer.dart';
import '../../../core/widgets/app_card.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  Future<void> _handleLogin(
    WidgetRef ref,
    String email,
    String password,
    bool rememberMe,
  ) async {
    final authController = ref.read(authControllerProvider.notifier);

    await authController.login(
      LoginRequest(
        email: email,
        password: password,
        deviceName: 'ORVANTA Android',
      ),
      rememberMe: rememberMe,
    );

    final authState = ref.read(authControllerProvider);

    if (authState.status != AuthStatus.authenticated) {
      return;
    }

    await ref.read(tenantControllerProvider.notifier).loadTenants();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    ref.listen(authControllerProvider, (previous, next) {
      if (next.status == AuthStatus.unauthenticated &&
          next.errorMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(next.errorMessage!)));
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 110,
              child: IgnorePointer(
                child: CustomPaint(painter: _LoginDecorationPainter()),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24),
                            child: LoginHeader(),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
                                child: LoginForm(
                                  onForgotPassword: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  ),
                                  onLogin: (email, password, rememberMe) =>
                                      _handleLogin(
                                        ref,
                                        email,
                                        password,
                                        rememberMe,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Spacer(),
                          const LoginFooter(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (authState.status == AuthStatus.loading)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x40103D32),
                  child: Center(
                    child: AppCard(
                      raised: true,
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoginDecorationPainter extends CustomPainter {
  const _LoginDecorationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.4, 0)
      ..cubicTo(
        size.width * 0.3,
        size.height * 0.5,
        size.width * 0.1,
        size.height * 0.35,
        0,
        size.height,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = AppColors.sage.withValues(alpha: 0.2),
    );
    final overlay = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.2, 0)
      ..cubicTo(
        size.width * 0.13,
        size.height * 0.28,
        size.width * 0.1,
        size.height * 0.65,
        0,
        size.height,
      )
      ..close();
    canvas.drawPath(
      overlay,
      Paint()..color = AppColors.sage.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
