import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/widgets/app_card.dart';
import '../core/widgets/app_loading.dart';
import '../features/announcements/data/announcement_repository.dart';
import '../features/attendance/data/employee_schedule_repository.dart';
import '../features/employee/data/employee_own_files_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/notifications/data/push_notifications.dart';
import '../features/payroll/data/employee_payslip_repository.dart';
import '../features/auth/providers/app_initializer.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/auth/providers/auth_state.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/attendance_admin/data/admin_attendance_repository.dart';
import '../features/attendance/data/attendance_history_repository.dart';
import '../features/attendance/data/attendance_clock_repository.dart';
import '../features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import '../features/dashboard/data/dashboard_repository.dart';
import '../features/dashboard/data/employee_dashboard_repository.dart';
import '../features/dashboard/data/admin_overtime_repository.dart';
import '../features/dashboard/data/admin_settings_repository.dart';
import '../features/dashboard/data/admin_payroll_repository.dart';
import '../features/employee/data/employee_creation_repository.dart';
import '../features/employee/data/employee_list_repository.dart';
import '../features/employee/data/employee_profile_repository.dart';
import '../features/organization/data/organization_repository.dart';
import '../features/leave/data/admin_leave_repository.dart';
import '../features/leave/data/employee_leave_repository.dart';
import '../features/overtime/data/employee_overtime_repository.dart';
import '../features/settings/data/company_holiday_repository.dart';
import '../features/settings/data/hr_user_repository.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/tenant/presentation/tenant_selection_screen.dart';
import '../features/tenant/providers/tenant_providers.dart';
import '../features/tenant/providers/tenant_state.dart';
import 'navigation/main_navigation_screen.dart';

class OrvantaApp extends StatelessWidget {
  const OrvantaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ORVANTA HRIS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AppEntryScreen(),
    );
  }
}

class AppEntryScreen extends ConsumerStatefulWidget {
  const AppEntryScreen({super.key});

  @override
  ConsumerState<AppEntryScreen> createState() => _AppEntryScreenState();
}

class _AppEntryScreenState extends ConsumerState<AppEntryScreen> {
  bool _splashFinished = false;

  void _finishSplash(BuildContext context) {
    if (mounted) {
      setState(() => _splashFinished = true);
    }
  }

  void _retryInitialization() {
    ref.invalidate(appInitializerProvider);
    ref.read(appInitializerProvider);
  }

  Future<void> _logout() async {
    try {
      await ref.read(authControllerProvider.notifier).logout();
    } catch (_) {
      // Sesi lokal sudah dibersihkan meski permintaan ke server gagal.
    }
  }

  void _handleSessionChange(AuthState? previous, AuthState next) {
    if (previous?.status != AuthStatus.authenticated ||
        next.status != AuthStatus.unauthenticated) {
      return;
    }
    // Halaman dan dialog milik sesi lama tidak boleh menutupi layar masuk.
    Navigator.of(context).popUntil((route) => route.isFirst);
    final message = next.errorMessage;
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, _handleSessionChange);
    final initialization = ref.watch(appInitializerProvider);

    if (!_splashFinished || initialization.isLoading) {
      return SplashScreen(onFinished: _finishSplash);
    }

    if (initialization.hasError) {
      return _InitializationErrorScreen(
        message: 'Terjadi kesalahan saat menyiapkan aplikasi.',
        onRetry: _retryInitialization,
        onLogout: _logout,
      );
    }

    final authState = ref.watch(authControllerProvider);

    if (authState.status == AuthStatus.error) {
      return _InitializationErrorScreen(
        message: authState.errorMessage ?? 'Gagal memulihkan sesi.',
        onRetry: _retryInitialization,
        onLogout: _logout,
      );
    }

    if (authState.status != AuthStatus.authenticated) {
      return const LoginScreen();
    }

    final tenantState = ref.watch(tenantControllerProvider);

    if (tenantState.status == TenantStatus.error) {
      return _InitializationErrorScreen(
        message: tenantState.errorMessage ?? 'Gagal memuat perusahaan.',
        onRetry: _retryInitialization,
        onLogout: _logout,
      );
    }

    if (tenantState.status == TenantStatus.selectionRequired) {
      return TenantSelectionScreen(
        tenants: tenantState.tenants,
        onSelected: (tenant) =>
            ref.read(tenantControllerProvider.notifier).selectTenant(tenant),
        onLogout: _logout,
      );
    }

    if (tenantState.status == TenantStatus.selected) {
      final tenant = tenantState.currentTenant;
      final user = authState.user;

      if (tenant == null || user == null) {
        return _InitializationErrorScreen(
          message: 'Data pengguna atau perusahaan tidak tersedia.',
          onRetry: _retryInitialization,
          onLogout: _logout,
        );
      }

      if (!tenant.canAccessAdminDashboard && !tenant.isEmployee) {
        return _InitializationErrorScreen(
          message: 'Role akun belum dikenali. Hubungi administrator.',
          onRetry: _retryInitialization,
          onLogout: _logout,
        );
      }

      return MainNavigationScreen(
        user: user,
        tenant: tenant,
        dashboardRepository: ref.read(dashboardRepositoryProvider),
        employeeDashboardRepository: ref.read(
          employeeDashboardRepositoryProvider,
        ),
        attendanceHistoryRepository: ref.read(
          attendanceHistoryRepositoryProvider,
        ),
        attendanceClockRepository: ref.read(attendanceClockRepositoryProvider),
        adminAttendanceRepository: ref.read(adminAttendanceRepositoryProvider),
        adminAttendanceConfigurationRepository: ref.read(
          adminAttendanceConfigurationRepositoryProvider,
        ),
        adminLeaveRepository: ref.read(adminLeaveRepositoryProvider),
        employeeLeaveRepository: ref.read(employeeLeaveRepositoryProvider),
        employeeOvertimeRepository: ref.read(
          employeeOvertimeRepositoryProvider,
        ),
        employeeScheduleRepository: ref.read(
          employeeScheduleRepositoryProvider,
        ),
        employeeOwnFilesRepository: ref.read(
          employeeOwnFilesRepositoryProvider,
        ),
        employeePayslipRepository: ref.read(employeePayslipRepositoryProvider),
        announcementRepository: ref.read(announcementRepositoryProvider),
        notificationRepository: ref.read(notificationRepositoryProvider),
        pushNotifications: ref.read(pushNotificationsProvider),
        adminOvertimeRepository: ref.read(adminOvertimeRepositoryProvider),
        adminSettingsRepository: ref.read(adminSettingsRepositoryProvider),
        adminPayrollRepository: ref.read(adminPayrollRepositoryProvider),
        employeeCreationRepository: ref.read(
          employeeCreationRepositoryProvider,
        ),
        employeeListRepository: ref.read(employeeListRepositoryProvider),
        employeeProfileRepository: ref.read(employeeProfileRepositoryProvider),
        organizationRepository: ref.read(organizationRepositoryProvider),
        companyHolidayRepository: ref.read(companyHolidayRepositoryProvider),
        hrUserRepository: ref.read(hrUserRepositoryProvider),
        onLogout: _logout,
      );
    }

    return const Scaffold(
      body: SafeArea(
        child: Padding(padding: EdgeInsets.all(20), child: AppSkeleton()),
      ),
    );
  }
}

class _InitializationErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  const _InitializationErrorScreen({
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const IconTile(
                AppIcons.cloudOffOutlined,
                size: 72,
                color: AppColors.errorDeep,
                background: AppColors.errorBackground,
              ),
              const SizedBox(height: 16),
              const Text(
                'Tidak dapat menyiapkan aplikasi',
                style: AppTypography.sectionTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(onPressed: onRetry, child: const Text('Coba Lagi')),
              const SizedBox(height: 8),
              TextButton(onPressed: onLogout, child: const Text('Keluar')),
            ],
          ),
        ),
      ),
    );
  }
}
