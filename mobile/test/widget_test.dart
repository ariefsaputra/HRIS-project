import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/presentation/login_screen.dart';
import 'package:absensi/features/auth/presentation/widgets/login_form.dart';

void main() {
  Widget createTestApp() {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LoginForm(
            onLogin: (email, password, rememberMe) async {},
            onForgotPassword: () {},
          ),
        ),
      ),
    );
  }

  testWidgets('login form displays all main elements', (tester) async {
    await tester.pumpWidget(createTestApp());

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.text('Gunakan Kode Tenant'), findsNothing);
  });

  testWidgets('password visibility can be toggled', (tester) async {
    await tester.pumpWidget(createTestApp());

    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );

    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isFalse,
    );

    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );
  });

  testWidgets('login form is usable on a small screen', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(createTestApp());

    await tester.ensureVisible(find.text('Masuk'));
    await tester.pump();

    expect(find.text('Masuk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login validates and submits existing form values', (
    tester,
  ) async {
    String? submittedEmail;
    String? submittedPassword;
    bool? submittedRememberMe;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: LoginForm(
              onForgotPassword: () {},
              onLogin: (email, password, rememberMe) async {
                submittedEmail = email;
                submittedPassword = password;
                submittedRememberMe = rememberMe;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    expect(submittedEmail, isNull);

    await tester.enterText(find.byType(TextFormField).first, ' invalid ');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Format email tidak valid'), findsOneWidget);
    expect(submittedEmail, isNull);

    await tester.enterText(
      find.byType(TextFormField).first,
      ' user@example.test ',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(submittedEmail, 'user@example.test');
    expect(submittedPassword, 'password');
    expect(submittedRememberMe, isTrue);

    await tester.tap(find.byType(Checkbox));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(submittedRememberMe, isFalse);
  });

  testWidgets('login screen fits a small screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('ORVANTA'), findsOneWidget);
    expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
