import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../features/announcements/data/announcement_repository.dart';
import '../../features/announcements/data/calendar_sync.dart';
import '../../features/announcements/presentation/employee_announcement_screen.dart';
import '../../features/announcements/presentation/employee_announcements_screen.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/attendance/presentation/employee_attendance_screen.dart';
import '../../features/attendance/data/attendance_history_repository.dart';
import '../../features/attendance/data/attendance_clock_repository.dart';
import '../../features/attendance_admin/presentation/admin_attendance_screen.dart';
import '../../features/attendance_admin/presentation/admin_attendance_configuration_screen.dart';
import '../../features/attendance_admin/presentation/employee_schedule_assignment_screen.dart';
import '../../features/attendance_admin/data/admin_attendance_repository.dart';
import '../../features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import '../../features/dashboard/presentation/admin_feature_screen.dart';
import '../../features/dashboard/data/dashboard_repository.dart';
import '../../features/dashboard/data/employee_dashboard_repository.dart';
import '../../features/dashboard/data/admin_overtime_repository.dart';
import '../../features/dashboard/data/admin_settings_repository.dart';
import '../../features/dashboard/data/admin_payroll_repository.dart';
import '../../features/dashboard/presentation/employee_dashboard_screen.dart';
import '../../features/employee/presentation/employee_add_screen.dart';
import '../../features/employee/data/employee_creation_repository.dart';
import '../../features/employee/data/employee_list_repository.dart';
import '../../features/employee/data/employee_profile_repository.dart';
import '../../features/employee/presentation/employee_profile_screen.dart';
import '../../features/employee/presentation/employee_list_screen.dart';
import '../../features/attendance/data/employee_schedule_repository.dart';
import '../../features/attendance/presentation/employee_schedule_screen.dart';
import '../../features/employee/data/employee_own_files_repository.dart';
import '../../features/employee/presentation/employee_own_files_screen.dart';
import '../../features/employee/presentation/employee_own_profile_screen.dart';
import '../../features/settings/data/company_holiday_repository.dart';
import '../../features/settings/data/hr_user_repository.dart';
import '../../features/settings/presentation/company_holidays_screen.dart';
import '../../features/settings/presentation/hr_users_screen.dart';
import '../../features/leave/presentation/admin_leave_screen.dart';
import '../../features/notifications/data/notification_inbox.dart';
import '../../features/notifications/data/notification_repository.dart';
import '../../features/notifications/data/push_notifications.dart';
import '../../features/payroll/data/employee_payslip_repository.dart';
import '../../features/payroll/presentation/employee_payslips_screen.dart';
import '../../features/leave/presentation/employee_leave_screen.dart';
import '../../features/leave/data/admin_leave_repository.dart';
import '../../features/leave/data/employee_leave_repository.dart';
import '../../features/organization/presentation/organization_screen.dart';
import '../../features/organization/data/organization_repository.dart';
import '../../features/organization/presentation/organization_list_screen.dart';
import '../../features/overtime/data/employee_overtime_repository.dart';
import '../../features/overtime/presentation/employee_overtime_screen.dart';
import '../../features/profile/presentation/account_screen.dart';
import '../../features/reports/presentation/admin_reports_screen.dart';
import '../../features/tenant/models/tenant_model.dart';
import 'widgets/app_navigation_drawer.dart';
import 'widgets/global_app_bar.dart';
import 'widgets/global_bottom_navigation.dart';
import '../../features/dashboard/presentation/admin_dashboard_screen.dart';
import '../../core/widgets/reveal.dart';

class MainNavigationScreen extends StatefulWidget {
  final UserModel user;
  final TenantModel tenant;
  final Future<void> Function()? onLogout;
  final DashboardRepository dashboardRepository;
  final EmployeeDashboardRepository employeeDashboardRepository;
  final AttendanceHistoryRepository attendanceHistoryRepository;
  final AttendanceClockRepository attendanceClockRepository;
  final AdminAttendanceRepository adminAttendanceRepository;
  final AdminAttendanceConfigurationRepository
  adminAttendanceConfigurationRepository;
  final AdminLeaveRepository adminLeaveRepository;
  final EmployeeLeaveRepository employeeLeaveRepository;
  final EmployeeOvertimeRepository employeeOvertimeRepository;
  final EmployeeScheduleRepository employeeScheduleRepository;
  final EmployeeOwnFilesRepository employeeOwnFilesRepository;
  final EmployeePayslipRepository employeePayslipRepository;
  final AnnouncementRepository announcementRepository;
  final NotificationRepository notificationRepository;
  final PushNotifications pushNotifications;
  final AdminOvertimeRepository adminOvertimeRepository;
  final AdminSettingsRepository adminSettingsRepository;
  final AdminPayrollRepository adminPayrollRepository;
  final EmployeeCreationRepository employeeCreationRepository;
  final EmployeeListRepository employeeListRepository;
  final EmployeeProfileRepository employeeProfileRepository;
  final OrganizationRepository organizationRepository;
  final CompanyHolidayRepository companyHolidayRepository;
  final HrUserRepository hrUserRepository;

  const MainNavigationScreen({
    super.key,
    required this.user,
    required this.tenant,
    this.onLogout,
    required this.dashboardRepository,
    required this.employeeDashboardRepository,
    required this.attendanceHistoryRepository,
    required this.attendanceClockRepository,
    required this.adminAttendanceRepository,
    required this.adminAttendanceConfigurationRepository,
    required this.adminLeaveRepository,
    required this.employeeLeaveRepository,
    required this.employeeOvertimeRepository,
    required this.employeeScheduleRepository,
    required this.employeeOwnFilesRepository,
    required this.employeePayslipRepository,
    required this.announcementRepository,
    required this.notificationRepository,
    required this.pushNotifications,
    required this.adminOvertimeRepository,
    required this.adminSettingsRepository,
    required this.adminPayrollRepository,
    required this.employeeCreationRepository,
    required this.employeeListRepository,
    required this.employeeProfileRepository,
    required this.organizationRepository,
    required this.companyHolidayRepository,
    required this.hrUserRepository,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  // static const Color forestGreen = Color(0xFF174E40);
  static const Color warmIvory = Color(0xFFF7F5EE);

  int _selectedIndex = 0;
  int _employeeRefreshVersion = 0;
  int _employeeActiveFilterVersion = 0;
  int _attendanceRefreshVersion = 0;
  int _historyRequestVersion = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late NotificationInbox _inbox;
  late CalendarSync _calendar;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _createInbox();
    _createCalendar();
    _startPush();
    // Pesan, pengingat, dan acara baru masuk begitu aplikasi dibuka lagi.
    _lifecycle = AppLifecycleListener(
      onShow: () {
        _inbox.load();
        _syncCalendar();
        if (_receivesPush) widget.pushNotifications.register();
      },
    );
  }

  @override
  void didUpdateWidget(covariant MainNavigationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.notificationRepository != widget.notificationRepository) {
      _inbox.dispose();
      _createInbox();
    }
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.user.email != widget.user.email ||
        oldWidget.announcementRepository != widget.announcementRepository) {
      _calendar.dispose();
      _createCalendar();
      _syncCalendar();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.pushNotifications.stop();
    _inbox.dispose();
    _calendar.dispose();
    super.dispose();
  }

  void _createInbox() {
    _inbox = NotificationInbox(
      widget.notificationRepository,
      widget.tenant.id,
      onOpen: _openNotification,
    )..load();
  }

  void _createCalendar() {
    _calendar = CalendarSync(
      widget.announcementRepository,
      widget.tenant.id,
      widget.user.email,
    );
  }

  /// HR tidak memutuskan pengajuan, jadi server tidak mengirim push untuknya.
  bool get _receivesPush => widget.tenant.isEmployee || widget.tenant.isOwner;

  Future<void> _startPush() async {
    if (!_receivesPush) return;
    await widget.pushNotifications.start(
      onOpened: _openPush,
      onReceived: _showPush,
    );
    // Android hanya menampilkan satu dialog izin pada satu waktu.
    if (mounted) _syncCalendar();
  }

  void _openPush(PushMessage message) {
    // Pesan perusahaan lain cukup membuka aplikasi.
    if (!mounted || message.tenantId != widget.tenant.id) return;
    _inbox.open(message.notification);
  }

  /// Android tidak menampilkan notifikasi selama aplikasi sedang dibuka.
  void _showPush(PushMessage message) {
    if (!mounted || message.tenantId != widget.tenant.id) return;
    _inbox.load();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${message.title}: ${message.body}'),
        persist: false,
        action: SnackBarAction(
          label: 'Buka',
          onPressed: () => _openPush(message),
        ),
      ),
    );
  }

  void _syncCalendar() {
    if (widget.tenant.isEmployee) _calendar.sync();
  }

  void _openNotification(AppNotification notification) {
    final navigator = Navigator.of(context);
    final mainRoute = ModalRoute.of(context)!;
    final open = switch (notification.eventType) {
      'leave_approval_needed' when _isAdmin => _openLeave,
      'overtime_approval_needed' when _isAdmin => () => _openAdminFeature(
        AdminFeaturePage.overtime,
      ),
      'leave_decided' => _openEmployeeLeave,
      'overtime_decided' => _openEmployeeOvertime,
      'payslip_published' => _openEmployeePayslips,
      'attendance_correction_decided' => _openAttendanceHistory,
      'announcement_published' ||
      'announcement_reminder' ||
      'announcement_cancelled' when notification.subjectId != null =>
        () => _openAnnouncement(notification.subjectId!),
      _ => null,
    };
    if (open == null) return;
    navigator.popUntil((route) => route == mainRoute);
    open();
  }

  bool get _isAdmin => widget.tenant.canAccessAdminDashboard;

  List<NavigationItem> get _navigationItems {
    if (_isAdmin) {
      return const [
        NavigationItem(
          label: 'Beranda',
          icon: AppIcons.homeOutlined,
          activeIcon: AppIcons.homeRounded,
        ),
        NavigationItem(
          label: 'Karyawan',
          icon: AppIcons.peopleOutlineRounded,
          activeIcon: AppIcons.peopleRounded,
        ),
        NavigationItem(
          label: 'Absensi',
          icon: AppIcons.calendarMonthOutlined,
          activeIcon: AppIcons.calendarMonthRounded,
        ),
        NavigationItem(
          label: 'Laporan',
          icon: AppIcons.barChartOutlined,
          activeIcon: AppIcons.barChartRounded,
        ),
        NavigationItem(
          label: 'Akun',
          icon: AppIcons.personOutlineRounded,
          activeIcon: AppIcons.personRounded,
        ),
      ];
    }

    return const [
      NavigationItem(
        label: 'Beranda',
        icon: AppIcons.homeOutlined,
        activeIcon: AppIcons.homeRounded,
      ),
      NavigationItem(
        label: 'Absensi',
        icon: AppIcons.calendarMonthOutlined,
        activeIcon: AppIcons.calendarMonthRounded,
      ),
      NavigationItem(
        label: 'Akun',
        icon: AppIcons.personOutlineRounded,
        activeIcon: AppIcons.personRounded,
      ),
    ];
  }

  List<Widget> get _pages {
    if (_isAdmin) {
      return [
        AdminDashboardScreen(
          tenant: widget.tenant,
          repository: widget.dashboardRepository,
          onEmployeesPressed: () => _selectTab(1),
          onActiveEmployeesPressed: _openActiveEmployees,
          onOrganizationPressed: _openOrganization,
          onAttendancePressed: () => _selectTab(2),
          onReportsPressed: () => _selectTab(3),
          onLeavePressed: _openLeave,
          onOvertimePressed: () => _openAdminFeature(AdminFeaturePage.overtime),
          onPayrollPressed: () => _openAdminFeature(AdminFeaturePage.payroll),
          onSettingsPressed: () => _openAdminFeature(AdminFeaturePage.settings),
        ),
        EmployeeListScreen(
          tenant: widget.tenant,
          repository: widget.employeeListRepository,
          profileRepository: widget.employeeProfileRepository,
          refreshVersion: _employeeRefreshVersion,
          activeFilterVersion: _employeeActiveFilterVersion,
          onAddSelected: _openEmployeeAdd,
          onEmployeeSelected: _openEmployeeProfile,
        ),
        AdminAttendanceScreen(
          tenant: widget.tenant,
          repository: widget.adminAttendanceRepository,
        ),
        AdminReportsScreen(
          tenant: widget.tenant,
          repository: widget.dashboardRepository,
        ),
        AccountScreen(
          user: widget.user,
          tenant: widget.tenant,
          onLogout: widget.onLogout,
        ),
      ];
    }

    if (!widget.tenant.isEmployee) {
      return [
        const _UnsupportedRole(),
        const _UnsupportedRole(),
        AccountScreen(
          user: widget.user,
          tenant: widget.tenant,
          onLogout: widget.onLogout,
        ),
      ];
    }

    return [
      EmployeeDashboardScreen(
        inbox: _inbox,
        user: widget.user,
        tenant: widget.tenant,
        onHistoryPressed: _openAttendanceHistory,
        repository: widget.employeeDashboardRepository,
        refreshVersion: _attendanceRefreshVersion,
        onAttendancePressed: () => _selectTab(1),
        onLeavePressed: _openEmployeeLeave,
        onOvertimePressed: _openEmployeeOvertime,
        onSchedulePressed: _openEmployeeSchedule,
        onDocumentsPressed: _openEmployeeOwnFiles,
        onPayslipsPressed: _openEmployeePayslips,
        onAnnouncementsPressed: _openAnnouncements,
        onAccountPressed: () => _selectTab(2),
      ),
      EmployeeAttendanceScreen(
        tenantId: widget.tenant.id,
        todayRepository: widget.employeeDashboardRepository,
        historyRepository: widget.attendanceHistoryRepository,
        clockRepository: widget.attendanceClockRepository,
        historyRequestVersion: _historyRequestVersion,
        onScheduleSelected: _openEmployeeSchedule,
        onAttendanceChanged: () => setState(() => _attendanceRefreshVersion++),
      ),
      AccountScreen(
        user: widget.user,
        tenant: widget.tenant,
        onProfilePressed: _openEmployeeOwnProfile,
        onLogout: widget.onLogout,
      ),
    ];
  }

  void _openEmployeeProfile(EmployeeListItem employee) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EmployeeProfileScreen(
          tenant: widget.tenant,
          employeeId: employee.id,
          repository: widget.employeeProfileRepository,
          onAssignSchedule: _assignEmployeeSchedule,
          onProfileUpdated: () => setState(() => _employeeRefreshVersion++),
        ),
      ),
    );
  }

  Future<bool> _assignEmployeeSchedule(EmployeeListItem employee) async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (routeContext) => EmployeeScheduleAssignmentScreen(
          tenant: widget.tenant,
          employee: employee,
          repository: widget.adminAttendanceConfigurationRepository,
          appBar: _subpageAppBar(routeContext, 'Penugasan jadwal'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
    return saved ?? false;
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  void _openAttendanceHistory() {
    setState(() {
      _historyRequestVersion++;
      _selectedIndex = 1;
    });
  }

  void _openActiveEmployees() {
    setState(() {
      _employeeActiveFilterVersion++;
      _selectedIndex = 1;
    });
  }

  Future<void> _openEmployeeAdd(EmployeeAddMethod method) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeAddScreen(
          method: method,
          tenant: widget.tenant,
          repository: widget.employeeCreationRepository,
          appBar: _subpageAppBar(routeContext, method.title),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
    if (mounted) setState(() => _employeeRefreshVersion++);
  }

  void _openOrganization() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => OrganizationScreen(
          tenant: widget.tenant,
          appBar: _subpageAppBar(routeContext, 'Organisasi'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
          onSectionSelected: (category) =>
              _openOrganizationList(routeContext, category),
        ),
      ),
    );
  }

  void _openOrganizationList(
    BuildContext routeContext,
    OrganizationCategory category,
  ) {
    Navigator.of(routeContext).push(
      MaterialPageRoute<void>(
        builder: (detailContext) => OrganizationListScreen(
          category: category,
          tenant: widget.tenant,
          repository: widget.organizationRepository,
          appBar: _subpageAppBar(detailContext, category.title),
          bottomNavigationBar: _subpageBottomNavigation(detailContext),
        ),
      ),
    );
  }

  void _openLeave() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => AdminLeaveScreen(
          tenant: widget.tenant,
          repository: widget.adminLeaveRepository,
          appBar: _subpageAppBar(routeContext, 'Cuti'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeeLeave() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeLeaveScreen(
          tenant: widget.tenant,
          repository: widget.employeeLeaveRepository,
          appBar: _subpageAppBar(routeContext, 'Cuti'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeeOvertime() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeOvertimeScreen(
          tenant: widget.tenant,
          repository: widget.employeeOvertimeRepository,
          appBar: _subpageAppBar(routeContext, 'Lembur'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeeSchedule() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeScheduleScreen(
          tenant: widget.tenant,
          repository: widget.employeeScheduleRepository,
          appBar: _subpageAppBar(routeContext, 'Jadwal Shift'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeeOwnProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeOwnProfileScreen(
          user: widget.user,
          tenant: widget.tenant,
          repository: widget.employeeOwnFilesRepository,
          appBar: _subpageAppBar(routeContext, 'Profil Saya'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeeOwnFiles() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeOwnFilesScreen(
          tenant: widget.tenant,
          repository: widget.employeeOwnFilesRepository,
          appBar: _subpageAppBar(routeContext, 'Dokumen Kerja'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openEmployeePayslips() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeePayslipsScreen(
          tenant: widget.tenant,
          repository: widget.employeePayslipRepository,
          appBar: _subpageAppBar(routeContext, 'Slip Gaji'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openAnnouncements() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => EmployeeAnnouncementsScreen(
          tenant: widget.tenant,
          repository: widget.announcementRepository,
          calendar: _calendar,
          onOpen: _openAnnouncement,
          appBar: _subpageAppBar(routeContext, 'Pengumuman'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  Future<void> _openAnnouncement(String id) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => EmployeeAnnouncementScreen(
        tenant: widget.tenant,
        announcementId: id,
        repository: widget.announcementRepository,
        onRead: _inbox.load,
        appBar: _subpageAppBar(routeContext, 'Pengumuman'),
        bottomNavigationBar: _subpageBottomNavigation(routeContext),
      ),
    ),
  );

  void _openAdminFeature(AdminFeaturePage page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => AdminFeatureScreen(
          page: page,
          tenant: widget.tenant,
          overtimeRepository: widget.adminOvertimeRepository,
          settingsRepository: widget.adminSettingsRepository,
          payrollRepository: widget.adminPayrollRepository,
          onAttendanceConfigurationPressed: () =>
              _openAttendanceConfiguration(routeContext),
          onEmployeesPressed: () {
            _returnToMainNavigation(routeContext);
            _selectTab(1);
          },
          onHolidaysPressed: () => _openHolidays(routeContext),
          onHrUsersPressed: () => _openHrUsers(routeContext),
          appBar: page == AdminFeaturePage.settings
              ? GlobalAppBar(
                  inbox: _inbox,
                  title: page.title,
                  companyName: widget.tenant.name,
                  centerTitle: false,
                  compact: true,
                  onMenuPressed: _showMenu,
                  onBackPressed: () => Navigator.of(routeContext).pop(),
                )
              : _subpageAppBar(routeContext, page.title),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openHolidays(BuildContext routeContext) {
    Navigator.of(routeContext).push(
      MaterialPageRoute<void>(
        builder: (detailContext) => CompanyHolidaysScreen(
          tenant: widget.tenant,
          repository: widget.companyHolidayRepository,
          appBar: _subpageAppBar(detailContext, 'Hari Libur'),
          bottomNavigationBar: _subpageBottomNavigation(detailContext),
        ),
      ),
    );
  }

  void _openHrUsers(BuildContext routeContext) {
    Navigator.of(routeContext).push(
      MaterialPageRoute<void>(
        builder: (detailContext) => HrUsersScreen(
          tenant: widget.tenant,
          repository: widget.hrUserRepository,
          appBar: _subpageAppBar(detailContext, 'Pengguna HR'),
          bottomNavigationBar: _subpageBottomNavigation(detailContext),
        ),
      ),
    );
  }

  void _openAttendanceConfiguration(BuildContext routeContext) {
    Navigator.of(routeContext).push(
      MaterialPageRoute<void>(
        builder: (detailContext) => AdminAttendanceConfigurationScreen(
          tenant: widget.tenant,
          repository: widget.adminAttendanceConfigurationRepository,
          appBar: _subpageAppBar(detailContext, 'Pengaturan Kerja'),
          bottomNavigationBar: _subpageBottomNavigation(detailContext),
        ),
      ),
    );
  }

  PreferredSizeWidget _subpageAppBar(BuildContext routeContext, String title) {
    return GlobalAppBar(
      inbox: _inbox,
      title: title,
      onMenuPressed: _showMenu,
      onBackPressed: () => Navigator.of(routeContext).pop(),
    );
  }

  Widget _subpageBottomNavigation(BuildContext routeContext) {
    return GlobalBottomNavigation(
      selectedIndex: _selectedIndex,
      items: _navigationItems,
      onItemSelected: (index) {
        _returnToMainNavigation(routeContext);
        _selectTab(index);
      },
    );
  }

  void _returnToMainNavigation(BuildContext routeContext) {
    final mainRoute = ModalRoute.of(context)!;
    Navigator.of(routeContext).popUntil((route) => route == mainRoute);
  }

  void _showMenu() {
    _scaffoldKey.currentState!.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final items = _navigationItems;
    final pages = _pages;
    final isEmployeeAttendance =
        widget.tenant.isEmployee && _selectedIndex == 1;
    final isEmployeeAccount = widget.tenant.isEmployee && _selectedIndex == 2;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: warmIvory,
      drawer: AppNavigationDrawer(
        user: widget.user,
        tenant: widget.tenant,
        items: items,
        selectedIndex: _selectedIndex,
        onItemSelected: _selectTab,
        shortcuts: _isAdmin
            ? [
                DrawerShortcut(
                  label: 'Organisasi',
                  icon: AppIcons.accountTreeOutlined,
                  onPressed: _openOrganization,
                ),
                DrawerShortcut(
                  label: 'Cuti',
                  icon: AppIcons.flightOutlined,
                  onPressed: _openLeave,
                ),
                DrawerShortcut(
                  label: 'Lembur',
                  icon: AppIcons.accessTimeRounded,
                  onPressed: () => _openAdminFeature(AdminFeaturePage.overtime),
                ),
                DrawerShortcut(
                  label: 'Payroll',
                  icon: AppIcons.accountBalanceWalletOutlined,
                  onPressed: () => _openAdminFeature(AdminFeaturePage.payroll),
                ),
                DrawerShortcut(
                  label: 'Pengaturan',
                  icon: AppIcons.settingsOutlined,
                  onPressed: () => _openAdminFeature(AdminFeaturePage.settings),
                ),
              ]
            : const [],
      ),
      appBar: GlobalAppBar(
        inbox: _inbox,
        onMenuPressed: _showMenu,
        compact: _isAdmin && _selectedIndex == 1,
        onBackPressed: isEmployeeAttendance || isEmployeeAccount
            ? () => _selectTab(0)
            : null,
        title: isEmployeeAttendance
            ? 'Absensi'
            : isEmployeeAccount
            ? 'Akun'
            : null,
        companyName: _isAdmin || widget.tenant.isEmployee || _selectedIndex == 2
            ? widget.tenant.name
            : null,
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (final (index, page) in pages.indexed)
            RevealOnActivate(active: index == _selectedIndex, child: page),
        ],
      ),
      bottomNavigationBar: GlobalBottomNavigation(
        selectedIndex: _selectedIndex,
        items: items,
        onItemSelected: _selectTab,
      ),
    );
  }
}

/// Peran yang tidak dikenal aplikasi tidak boleh melihat menu peran lain.
class _UnsupportedRole extends StatelessWidget {
  const _UnsupportedRole();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Peran akun Anda belum bisa memakai aplikasi ini. Hubungi owner '
        'perusahaan.',
        textAlign: TextAlign.center,
      ),
    ),
  );
}
