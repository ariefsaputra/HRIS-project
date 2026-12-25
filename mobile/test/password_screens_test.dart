import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/auth/data/auth_remote_data_source.dart';
import 'package:absensi/features/auth/presentation/change_password_screen.dart';
import 'package:absensi/features/auth/presentation/forgot_password_screen.dart';
import 'package:absensi/features/auth/providers/auth_providers.dart';
import 'package:absensi/features/auth/repositories/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<RequestOptions> requests;
  late Response<dynamic> Function(RequestOptions) answer;

  Future<void> open(WidgetTester tester, Widget screen) async {
    requests = [];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          final response = answer(options);
          if ((response.statusCode ?? 0) < 400) {
            handler.resolve(response);
          } else {
            handler.reject(
              DioException(requestOptions: options, response: response),
            );
          }
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            AuthRepository(
              remoteDataSource: AuthRemoteDataSource(dio),
              secureStorage: SecureStorage(),
            ),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => screen),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  Response<dynamic> reply(RequestOptions options, int status, [Object? data]) =>
      Response(requestOptions: options, statusCode: status, data: data);

  testWidgets('forgot password asks the server for a reset link', (
    tester,
  ) async {
    answer = (options) => reply(options, 202);
    await open(tester, const ForgotPasswordScreen());

    await tester.enterText(find.byType(TextFormField), 'bukan email');
    await tester.tap(find.text('Kirim tautan'));
    await tester.pumpAndSettle();
    expect(find.text('Isi alamat email yang valid'), findsOneWidget);
    expect(requests, isEmpty);

    await tester.enterText(find.byType(TextFormField), ' ayu@example.test ');
    await tester.tap(find.text('Kirim tautan'));
    await tester.pumpAndSettle();
    expect(requests.single.path, '/auth/password/forgot');
    expect(requests.single.data, {'email': 'ayu@example.test'});
    expect(find.textContaining('Periksa email Anda'), findsOneWidget);
  });

  testWidgets('change password explains a wrong current password', (
    tester,
  ) async {
    answer = (options) =>
        reply(options, 422, {'code': 'CURRENT_PASSWORD_INVALID'});
    await open(tester, const ChangePasswordScreen());

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'OldPassword!1234');
    await tester.enterText(fields.at(1), 'short');
    await tester.enterText(fields.at(2), 'different');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi minimal 12 karakter'), findsOneWidget);
    expect(find.text('Ulangi kata sandi yang sama'), findsOneWidget);
    expect(requests, isEmpty);

    await tester.enterText(fields.at(1), 'NewPassword!4567');
    await tester.enterText(fields.at(2), 'NewPassword!4567');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);

    answer = (options) => reply(options, 204);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(requests.last.method, 'PUT');
    expect(requests.last.data, {
      'current_password': 'OldPassword!1234',
      'password': 'NewPassword!4567',
      'password_confirmation': 'NewPassword!4567',
    });
    expect(find.text('Buka'), findsOneWidget);
    expect(find.textContaining('berhasil diubah'), findsOneWidget);
  });
}
