import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/attendance/data/attendance_camera.dart';
import 'package:absensi/core/location/device_location_service.dart';
import 'package:absensi/features/attendance/presentation/employee_attendance_screen.dart';
import 'package:absensi/features/announcements/data/announcement_repository.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:absensi/features/dashboard/presentation/admin_feature_screen.dart';
import 'package:absensi/features/dashboard/presentation/employee_dashboard_screen.dart';
import 'package:absensi/features/notifications/data/notification_inbox.dart';
import 'package:absensi/features/attendance/data/attendance_clock_repository.dart';
import 'package:absensi/features/attendance/data/attendance_history_repository.dart';
import 'package:absensi/features/attendance/data/employee_schedule_repository.dart';
import 'package:absensi/features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import 'package:absensi/features/attendance_admin/data/admin_attendance_repository.dart';
import 'package:absensi/features/dashboard/data/admin_overtime_repository.dart';
import 'package:absensi/features/dashboard/data/admin_payroll_repository.dart';
import 'package:absensi/features/dashboard/data/admin_settings_repository.dart';
import 'package:absensi/features/dashboard/data/dashboard_repository.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:absensi/features/employee/data/employee_creation_repository.dart';
import 'package:absensi/features/employee/data/employee_list_repository.dart';
import 'package:absensi/features/employee/data/employee_own_files_repository.dart';
import 'package:absensi/features/employee/data/employee_profile_repository.dart';
import 'package:absensi/features/leave/data/admin_leave_repository.dart';
import 'package:absensi/features/leave/data/employee_leave_repository.dart';
import 'package:absensi/features/notifications/data/notification_repository.dart';
import 'package:absensi/features/notifications/data/push_notifications.dart';
import 'package:absensi/features/organization/data/organization_repository.dart';
import 'package:absensi/features/overtime/data/employee_overtime_repository.dart';
import 'package:absensi/features/payroll/data/employee_payslip_repository.dart';
import 'package:absensi/features/settings/data/company_holiday_repository.dart';
import 'package:absensi/features/settings/data/hr_user_repository.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

/// API tiruan: jawaban per path, 503 untuk path yang tidak disiapkan.
class FakeApi implements HttpClientAdapter {
  final Map<String, Object?> responses;
  final requests = <RequestOptions>[];

  /// Status dan isi untuk permintaan selain GET, bila harus gagal.
  (int, Object)? writeFailure;

  FakeApi([Map<String, Object?>? responses]) : responses = responses ?? {};

  Dio dio() =>
      Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = this;

  List<String> get writes => [
    for (final request in requests)
      if (request.method != 'GET') '${request.method} ${request.path}',
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.method != 'GET') {
      final (status, body) = writeFailure ?? (200, const {'data': null});
      return _json(status, body);
    }
    return responses.containsKey(options.path)
        ? _json(200, responses[options.path])
        : _json(503, const {'message': 'unavailable'});
  }

  ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

/// Firebase tiruan.
class FakePushMessaging implements PushMessaging {
  final bool available;
  final PushMessage? initial;
  final openedMessages = StreamController<PushMessage>.broadcast();
  final receivedMessages = StreamController<PushMessage>.broadcast();
  final newIds = StreamController<String>.broadcast();
  int permissionRequests = 0;

  FakePushMessaging({this.available = true, this.initial});

  @override
  Future<bool> initialize() async => available;

  @override
  Future<void> requestPermission() async => permissionRequests++;

  @override
  Future<void> register() async => newIds.add('phone-1');

  @override
  Future<PushMessage?> initialMessage() async => initial;

  @override
  Stream<String> get registrations => newIds.stream;

  @override
  Stream<PushMessage> get opened => openedMessages.stream;

  @override
  Stream<PushMessage> get received => receivedMessages.stream;
}

/// Navigasi utama dengan [api] sebagai server untuk repository yang tidak
/// diberikan.
MainNavigationScreen mainNavigation({
  required UserModel user,
  required TenantModel tenant,
  FakeApi? api,
  Future<void> Function()? onLogout,
  DashboardRepository? dashboardRepository,
  EmployeeDashboardRepository? employeeDashboardRepository,
  AttendanceHistoryRepository? attendanceHistoryRepository,
  AttendanceClockRepository? attendanceClockRepository,
  AdminAttendanceRepository? adminAttendanceRepository,
  AdminAttendanceConfigurationRepository?
  adminAttendanceConfigurationRepository,
  AdminLeaveRepository? adminLeaveRepository,
  EmployeeLeaveRepository? employeeLeaveRepository,
  EmployeeOvertimeRepository? employeeOvertimeRepository,
  EmployeeScheduleRepository? employeeScheduleRepository,
  EmployeeOwnFilesRepository? employeeOwnFilesRepository,
  EmployeePayslipRepository? employeePayslipRepository,
  AnnouncementRepository? announcementRepository,
  NotificationRepository? notificationRepository,
  PushMessaging? pushMessaging,
  AdminOvertimeRepository? adminOvertimeRepository,
  AdminSettingsRepository? adminSettingsRepository,
  AdminPayrollRepository? adminPayrollRepository,
  EmployeeCreationRepository? employeeCreationRepository,
  EmployeeListRepository? employeeListRepository,
  EmployeeProfileRepository? employeeProfileRepository,
  OrganizationRepository? organizationRepository,
  CompanyHolidayRepository? companyHolidayRepository,
  HrUserRepository? hrUserRepository,
}) {
  final dio = (api ?? FakeApi()).dio();
  return MainNavigationScreen(
    user: user,
    tenant: tenant,
    onLogout: onLogout,
    dashboardRepository: dashboardRepository ?? DashboardRepository(dio),
    employeeDashboardRepository:
        employeeDashboardRepository ?? EmployeeDashboardRepository(dio),
    attendanceHistoryRepository:
        attendanceHistoryRepository ?? AttendanceHistoryRepository(dio),
    attendanceClockRepository:
        attendanceClockRepository ??
        AttendanceClockRepository(dio, SecureStorage()),
    adminAttendanceRepository:
        adminAttendanceRepository ?? AdminAttendanceRepository(dio),
    adminAttendanceConfigurationRepository:
        adminAttendanceConfigurationRepository ??
        AdminAttendanceConfigurationRepository(dio),
    adminLeaveRepository: adminLeaveRepository ?? AdminLeaveRepository(dio),
    employeeLeaveRepository:
        employeeLeaveRepository ?? EmployeeLeaveRepository(dio),
    employeeOvertimeRepository:
        employeeOvertimeRepository ?? EmployeeOvertimeRepository(dio),
    employeeScheduleRepository:
        employeeScheduleRepository ?? EmployeeScheduleRepository(dio),
    employeeOwnFilesRepository:
        employeeOwnFilesRepository ?? EmployeeOwnFilesRepository(dio),
    employeePayslipRepository:
        employeePayslipRepository ?? EmployeePayslipRepository(dio),
    announcementRepository:
        announcementRepository ?? AnnouncementRepository(dio),
    notificationRepository:
        notificationRepository ?? NotificationRepository(dio),
    pushNotifications: PushNotifications(
      dio,
      SecureStorage(),
      pushMessaging ?? FakePushMessaging(available: false),
    ),
    adminOvertimeRepository:
        adminOvertimeRepository ?? AdminOvertimeRepository(dio),
    adminSettingsRepository:
        adminSettingsRepository ?? AdminSettingsRepository(dio),
    adminPayrollRepository:
        adminPayrollRepository ?? AdminPayrollRepository(dio),
    employeeCreationRepository:
        employeeCreationRepository ?? EmployeeCreationRepository(dio),
    employeeListRepository:
        employeeListRepository ?? EmployeeListRepository(dio),
    employeeProfileRepository:
        employeeProfileRepository ?? EmployeeProfileRepository(dio),
    organizationRepository:
        organizationRepository ?? OrganizationRepository(dio),
    companyHolidayRepository:
        companyHolidayRepository ?? CompanyHolidayRepository(dio),
    hrUserRepository: hrUserRepository ?? HrUserRepository(dio),
  );
}

AdminDashboardScreen adminDashboard({
  required TenantModel tenant,
  DashboardRepository? repository,
}) => AdminDashboardScreen(
  tenant: tenant,
  repository: repository ?? DashboardRepository(FakeApi().dio()),
  onEmployeesPressed: () {},
  onActiveEmployeesPressed: () {},
  onOrganizationPressed: () {},
  onAttendancePressed: () {},
  onReportsPressed: () {},
  onLeavePressed: () {},
  onOvertimePressed: () {},
  onPayrollPressed: () {},
  onSettingsPressed: () {},
);

AdminFeatureScreen adminFeature({
  required AdminFeaturePage page,
  required TenantModel tenant,
  required PreferredSizeWidget appBar,
  required Widget bottomNavigationBar,
  AdminOvertimeRepository? overtimeRepository,
  AdminSettingsRepository? settingsRepository,
  AdminPayrollRepository? payrollRepository,
}) {
  final dio = FakeApi().dio();
  return AdminFeatureScreen(
    page: page,
    tenant: tenant,
    appBar: appBar,
    bottomNavigationBar: bottomNavigationBar,
    overtimeRepository: overtimeRepository ?? AdminOvertimeRepository(dio),
    settingsRepository: settingsRepository ?? AdminSettingsRepository(dio),
    payrollRepository: payrollRepository ?? AdminPayrollRepository(dio),
    onAttendanceConfigurationPressed: () {},
    onEmployeesPressed: () {},
    onHolidaysPressed: () {},
    onHrUsersPressed: () {},
  );
}

EmployeeDashboardScreen employeeDashboard({
  required UserModel user,
  required TenantModel tenant,
  required EmployeeDashboardRepository repository,
}) => EmployeeDashboardScreen(
  user: user,
  tenant: tenant,
  repository: repository,
  inbox: NotificationInbox(
    NotificationRepository(FakeApi().dio()),
    tenant.id,
    onOpen: (_) {},
  ),
  onAccountPressed: () {},
  onAttendancePressed: () {},
  onHistoryPressed: () {},
  onLeavePressed: () {},
  onOvertimePressed: () {},
  onSchedulePressed: () {},
  onDocumentsPressed: () {},
  onPayslipsPressed: () {},
  onAnnouncementsPressed: () {},
);

EmployeeAttendanceScreen employeeAttendance({
  String tenantId = 'tenant-1',
  EmployeeDashboardRepository? todayRepository,
  AttendanceHistoryRepository? historyRepository,
  AttendanceClockRepository? clockRepository,
  AttendanceCamera? camera,
  DeviceLocationService? locationService,
}) {
  final dio = FakeApi().dio();
  return EmployeeAttendanceScreen(
    tenantId: tenantId,
    todayRepository: todayRepository ?? EmployeeDashboardRepository(dio),
    historyRepository: historyRepository ?? AttendanceHistoryRepository(dio),
    clockRepository:
        clockRepository ?? AttendanceClockRepository(dio, SecureStorage()),
    camera: camera,
    locationService: locationService,
    onScheduleSelected: () {},
  );
}
