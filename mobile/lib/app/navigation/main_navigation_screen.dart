import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../features/auth/models/user_model.dart';
import '../../features/attendance/presentation/employee_attendance_screen.dart';
import '../../features/attendance/data/attendance_history_repository.dart';
import '../../features/attendance/data/attendance_clock_repository.dart';
import '../../features/attendance_admin/presentation/admin_attendance_screen.dart';
import '../../features/attendance_admin/presentation/admin_attendance_configuration_screen.dart';
import '../../features/attendance_admin/data/admin_attendance_repository.dart';
import '../../features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import '../../features/dashboard/presentation/admin_feature_preview_screen.dart';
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
import '../../features/leave/presentation/admin_leave_screen.dart';
import '../../features/notifications/data/notification_inbox.dart';
import '../../features/notifications/data/notification_repository.dart';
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

class MainNavigationScreen extends StatefulWidget {
  final UserModel user;
  final TenantModel tenant;
  final Future<void> Function()? onLogout;
  final DashboardRepository? dashboardRepository;
  final EmployeeDashboardRepository? employeeDashboardRepository;
  final AttendanceHistoryRepository? attendanceHistoryRepository;
  final AttendanceClockRepository? attendanceClockRepository;
  final AdminAttendanceRepository? adminAttendanceRepository;
  final AdminAttendanceConfigurationRepository?
  adminAttendanceConfigurationRepository;
  final AdminLeaveRepository? adminLeaveRepository;
  final EmployeeLeaveRepository? employeeLeaveRepository;
  final EmployeeOvertimeRepository? employeeOvertimeRepository;
  final EmployeeScheduleRepository? employeeScheduleRepository;
  final EmployeeOwnFilesRepository? employeeOwnFilesRepository;
  final EmployeePayslipRepository? employeePayslipRepository;
  final NotificationRepository? notificationRepository;
  final AdminOvertimeRepository? adminOvertimeRepository;
  final AdminSettingsRepository? adminSettingsRepository;
  final AdminPayrollRepository? adminPayrollRepository;
  final EmployeeCreationRepository? employeeCreationRepository;
  final EmployeeListRepository? employeeListRepository;
  final EmployeeProfileRepository? employeeProfileRepository;
  final OrganizationRepository? organizationRepository;

  const MainNavigationScreen({
    super.key,
    required this.user,
    required this.tenant,
    this.onLogout,
    this.dashboardRepository,
    this.employeeDashboardRepository,
    this.attendanceHistoryRepository,
    this.attendanceClockRepository,
    this.adminAttendanceRepository,
    this.adminAttendanceConfigurationRepository,
    this.adminLeaveRepository,
    this.employeeLeaveRepository,
    this.employeeOvertimeRepository,
    this.employeeScheduleRepository,
    this.employeeOwnFilesRepository,
    this.employeePayslipRepository,
    this.notificationRepository,
    this.adminOvertimeRepository,
    this.adminSettingsRepository,
    this.adminPayrollRepository,
    this.employeeCreationRepository,
    this.employeeListRepository,
    this.employeeProfileRepository,
    this.organizationRepository,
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
  NotificationInbox? _inbox;

  @override
  void initState() {
    super.initState();
    _createInbox();
  }

  @override
  void didUpdateWidget(covariant MainNavigationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.notificationRepository != widget.notificationRepository) {
      _inbox?.dispose();
      _createInbox();
    }
  }

  @override
  void dispose() {
    _inbox?.dispose();
    super.dispose();
  }

  void _createInbox() {
    _inbox = switch (widget.notificationRepository) {
      final repository? => NotificationInbox(
        repository,
        widget.tenant.id,
        onOpen: _openNotification,
      )..load(),
      null => null,
    };
  }

  void _openNotification(AppNotification notification) {
    final navigator = Navigator.of(context);
    final mainRoute = ModalRoute.of(context)!;
    final open = switch (notification.eventType) {
      'leave_approval_needed' when _isAdmin => _openLeave,
      'leave_decided' when widget.employeeLeaveRepository != null =>
        _openEmployeeLeave,
      'payslip_published' when widget.employeePayslipRepository != null =>
        _openEmployeePayslips,
      'attendance_correction_decided'
          when widget.attendanceHistoryRepository != null =>
        _openAttendanceHistory,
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
          onOvertimePressed: () => _openAdminPreview(AdminPreviewPage.overtime),
          onPayrollPressed: () => _openAdminPreview(AdminPreviewPage.payroll),
          onSettingsPressed: () => _openAdminPreview(AdminPreviewPage.settings),
        ),
        EmployeeListScreen(
          tenant: widget.tenant,
          canCreateSingle: widget.employeeCreationRepository != null,
          repository: widget.employeeListRepository,
          profileRepository: widget.employeeProfileRepository,
          refreshVersion: _employeeRefreshVersion,
          activeFilterVersion: _employeeActiveFilterVersion,
          onAddSelected: _openEmployeeAdd,
          onEmployeeSelected: widget.employeeProfileRepository == null
              ? null
              : _openEmployeeProfile,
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

    return [
      widget.tenant.isEmployee
          ? EmployeeDashboardScreen(
              user: widget.user,
              tenant: widget.tenant,
              onHistoryPressed: widget.attendanceHistoryRepository == null
                  ? null
                  : _openAttendanceHistory,
              repository: widget.employeeDashboardRepository,
              refreshVersion: _attendanceRefreshVersion,
              onAttendancePressed: widget.attendanceClockRepository == null
                  ? null
                  : () => _selectTab(1),
              onLeavePressed: widget.employeeLeaveRepository == null
                  ? null
                  : _openEmployeeLeave,
              onOvertimePressed: widget.employeeOvertimeRepository == null
                  ? null
                  : _openEmployeeOvertime,
              onSchedulePressed: widget.employeeScheduleRepository == null
                  ? null
                  : _openEmployeeSchedule,
              onDocumentsPressed: widget.employeeOwnFilesRepository == null
                  ? null
                  : _openEmployeeOwnFiles,
              onPayslipsPressed: widget.employeePayslipRepository == null
                  ? null
                  : _openEmployeePayslips,
              onAccountPressed: () => _selectTab(2),
            )
          : _DashboardPlaceholder(tenantName: widget.tenant.name),
      widget.tenant.isEmployee
          ? EmployeeAttendanceScreen(
              tenantId: widget.tenant.id,
              todayRepository: widget.employeeDashboardRepository,
              historyRepository: widget.attendanceHistoryRepository,
              clockRepository: widget.attendanceClockRepository,
              historyRequestVersion: _historyRequestVersion,
              onAttendanceChanged: () =>
                  setState(() => _attendanceRefreshVersion++),
            )
          : const _PagePlaceholder(title: 'Absensi'),
      AccountScreen(
        user: widget.user,
        tenant: widget.tenant,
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
          repository: widget.employeeProfileRepository!,
          onAttendanceAssignmentSelected: _openEmployeeAttendanceAssignment,
          onProfileUpdated: () => setState(() => _employeeRefreshVersion++),
        ),
      ),
    );
  }

  void _openEmployeeAttendanceAssignment(EmployeeListItem employee) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => AdminAttendanceConfigurationScreen(
          tenant: widget.tenant,
          employee: employee,
          appBar: _subpageAppBar(routeContext, 'Penugasan absensi'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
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
          isConnected: widget.organizationRepository != null,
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
          repository: widget.employeeLeaveRepository!,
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
          repository: widget.employeeOvertimeRepository!,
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
          repository: widget.employeeScheduleRepository!,
          appBar: _subpageAppBar(routeContext, 'Jadwal Shift'),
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
          repository: widget.employeeOwnFilesRepository!,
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
          repository: widget.employeePayslipRepository!,
          appBar: _subpageAppBar(routeContext, 'Slip Gaji'),
          bottomNavigationBar: _subpageBottomNavigation(routeContext),
        ),
      ),
    );
  }

  void _openAdminPreview(AdminPreviewPage page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => AdminFeaturePreviewScreen(
          page: page,
          tenant: widget.tenant,
          overtimeRepository: widget.adminOvertimeRepository,
          settingsRepository: widget.adminSettingsRepository,
          payrollRepository: widget.adminPayrollRepository,
          onAttendanceConfigurationPressed: page == AdminPreviewPage.settings
              ? () => _openAttendanceConfiguration(routeContext)
              : null,
          onEmployeesPressed: page == AdminPreviewPage.settings
              ? () {
                  _returnToMainNavigation(routeContext);
                  _selectTab(1);
                }
              : null,
          appBar: page == AdminPreviewPage.settings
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
                  onPressed: () => _openAdminPreview(AdminPreviewPage.overtime),
                ),
                DrawerShortcut(
                  label: 'Payroll',
                  icon: AppIcons.accountBalanceWalletOutlined,
                  onPressed: () => _openAdminPreview(AdminPreviewPage.payroll),
                ),
                DrawerShortcut(
                  label: 'Pengaturan',
                  icon: AppIcons.settingsOutlined,
                  onPressed: () => _openAdminPreview(AdminPreviewPage.settings),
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
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: GlobalBottomNavigation(
        selectedIndex: _selectedIndex,
        items: items,
        onItemSelected: _selectTab,
      ),
    );
  }
}

class _DashboardPlaceholder extends StatelessWidget {
  final String tenantName;

  const _DashboardPlaceholder({required this.tenantName});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Selamat Datang!',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF174E40),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Kelola aktivitas SDM perusahaan Anda.'),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF174E40),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Perusahaan',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Text(
                  tenantName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PagePlaceholder extends StatelessWidget {
  final String title;

  const _PagePlaceholder({required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Halaman $title',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: forestGreen,
        ),
      ),
    );
  }

  static const Color forestGreen = Color(0xFF174E40);
}
