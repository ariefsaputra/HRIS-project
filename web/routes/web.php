<?php

use App\Http\Controllers\Api\V1\EmailVerificationController;
use App\Http\Controllers\EmployeeActivationController;
use App\Http\Controllers\HrInvitationController;
use App\Http\Controllers\PasswordResetController;
use App\Http\Controllers\PortalAnnouncementController;
use App\Http\Controllers\PortalAttendanceCorrectionController;
use App\Http\Controllers\PortalCompanySetupController;
use App\Http\Controllers\PortalController;
use App\Http\Controllers\PortalEmployeeController;
use App\Http\Controllers\PortalEmployeeFileController;
use App\Http\Controllers\PortalEmployeeImportController;
use App\Http\Controllers\PortalEmployeeInvitationController;
use App\Http\Controllers\PortalHrUserController;
use App\Http\Controllers\PortalLeaveController;
use App\Http\Controllers\PortalLeaveSettingsController;
use App\Http\Controllers\PortalOrganizationController;
use App\Http\Controllers\PortalOvertimeController;
use App\Http\Controllers\PortalPayrollController;
use App\Http\Controllers\PortalRegistrationController;
use App\Http\Controllers\PortalReportController;
use App\Http\Controllers\PortalWorkLocationController;
use App\Http\Controllers\PortalWorkScheduleController;
use App\Http\Controllers\PrivateFileController;
use App\Http\Middleware\EnsureTenantOwner;
use App\Http\Middleware\ResolvePortalEmployeeTenant;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/daftar', [PortalRegistrationController::class, 'create'])->name('registration.create');
Route::post('/daftar', [PortalRegistrationController::class, 'store'])
    ->middleware('throttle:auth')
    ->name('registration.store');
Route::get('/daftar/periksa-email', [PortalRegistrationController::class, 'sent'])->name('registration.sent');
Route::post('/daftar/kirim-ulang', [PortalRegistrationController::class, 'resend'])
    ->middleware('throttle:auth-resend-verification')
    ->name('registration.resend');

Route::get('/portal', [PortalController::class, 'login'])->name('login');
Route::post('/portal', [PortalController::class, 'authenticate'])
    ->middleware('throttle:portal-login')
    ->name('portal.authenticate');
Route::get('/portal/dashboard', [PortalController::class, 'dashboard'])
    ->middleware('auth')
    ->name('portal.dashboard');
Route::get('/portal/karyawan', [PortalController::class, 'employees'])
    ->middleware('auth')
    ->name('portal.employees');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, 'throttle:hr-core'])
    ->prefix('/portal/karyawan/{tenant}')
    ->group(function (): void {
        Route::post('/', [PortalEmployeeController::class, 'store'])->name('portal.employees.store');
        Route::get('/{employee}/profil', [PortalController::class, 'employeeProfile'])->whereUuid('employee')->name('portal.employees.profile');
        Route::middleware(EnsureTenantOwner::class)->group(function (): void {
            Route::middleware('throttle:hr-core-files')->group(function (): void {
                Route::get('/impor/template', [PortalEmployeeImportController::class, 'template'])->name('portal.employees.import.template');
                Route::post('/impor', [PortalEmployeeImportController::class, 'store'])->name('portal.employees.import');
            });
            Route::patch('/{employee}', [PortalEmployeeController::class, 'update'])->whereUuid('employee')->name('portal.employees.update');
            Route::patch('/{employee}/status', [PortalEmployeeController::class, 'updateStatus'])->whereUuid('employee')->name('portal.employees.status');
            Route::delete('/{employee}', [PortalEmployeeController::class, 'destroy'])->whereUuid('employee')->name('portal.employees.destroy');
            Route::post('/{employee}/lokasi-tambahan', [PortalEmployeeController::class, 'assignAdditionalLocation'])->whereUuid('employee')->name('portal.employees.additional-location');
            Route::delete('/{employee}/lokasi-tambahan/{assignment}', [PortalEmployeeController::class, 'archiveAdditionalLocation'])->whereUuid('employee')->whereUuid('assignment')->name('portal.employees.additional-location.archive');
            Route::put('/{employee}/saldo-cuti/{leaveType}/{year}', [PortalLeaveSettingsController::class, 'allocate'])->whereUuid(['employee', 'leaveType'])->whereNumber('year')->name('portal.employees.leave-balance');
            Route::post('/{employee}/akun/nonaktifkan', [PortalEmployeeInvitationController::class, 'suspend'])->whereUuid('employee')->name('portal.employees.account.suspend');
            Route::post('/{employee}/akun/aktifkan', [PortalEmployeeInvitationController::class, 'restore'])->whereUuid('employee')->name('portal.employees.account.restore');
            Route::whereUuid(['employee', 'contract', 'document'])->group(function (): void {
                Route::post('/{employee}/kontrak', [PortalEmployeeFileController::class, 'storeContract'])->name('portal.employees.contracts.store');
                Route::patch('/{employee}/kontrak/{contract}', [PortalEmployeeFileController::class, 'updateContract'])->name('portal.employees.contracts.update');
                Route::post('/{employee}/dokumen', [PortalEmployeeFileController::class, 'storeDocument'])->middleware('throttle:hr-core-files')->name('portal.employees.documents.store');
                Route::put('/{employee}/dokumen/{document}/bagikan', [PortalEmployeeFileController::class, 'shareDocument'])->name('portal.employees.documents.share');
                Route::delete('/{employee}/dokumen/{document}', [PortalEmployeeFileController::class, 'archiveDocument'])->name('portal.employees.documents.archive');
                Route::get('/{employee}/dokumen/{document}/unduh', [PortalEmployeeFileController::class, 'downloadDocument'])->name('portal.employees.documents.download');
                Route::post('/{employee}/foto', [PortalEmployeeFileController::class, 'storePhoto'])->middleware('throttle:hr-core-files')->name('portal.employees.photo.store');
                Route::delete('/{employee}/foto', [PortalEmployeeFileController::class, 'deletePhoto'])->name('portal.employees.photo.destroy');
            });
            Route::middleware('throttle:employee-invitations')->whereUuid(['employee', 'invitation'])->group(function (): void {
                Route::post('/{employee}/undangan', [PortalEmployeeInvitationController::class, 'store'])->name('portal.employees.invitations.store');
                Route::post('/{employee}/undangan/{invitation}/kirim-ulang', [PortalEmployeeInvitationController::class, 'resend'])->name('portal.employees.invitations.resend');
                Route::delete('/{employee}/undangan/{invitation}', [PortalEmployeeInvitationController::class, 'cancel'])->name('portal.employees.invitations.cancel');
            });
        });
    });
Route::get('/portal/karyawan/{tenant}/{employee}/foto', [PortalEmployeeFileController::class, 'showPhoto'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, 'throttle:employee-photos'])
    ->whereUuid('employee')
    ->name('portal.employees.photo');
Route::get('/portal/organisasi', [PortalOrganizationController::class, 'show'])
    ->middleware('auth')
    ->name('portal.organization');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->prefix('/portal/organisasi/{tenant}')
    ->whereUuid(['department', 'position', 'location'])
    ->group(function (): void {
        Route::put('/perusahaan', [PortalOrganizationController::class, 'updateCompany'])->name('portal.organization.company');
        Route::post('/departemen', [PortalOrganizationController::class, 'storeDepartment'])->name('portal.organization.departments.store');
        Route::patch('/departemen/{department}', [PortalOrganizationController::class, 'updateDepartment'])->name('portal.organization.departments.update');
        Route::post('/jabatan', [PortalOrganizationController::class, 'storePosition'])->name('portal.organization.positions.store');
        Route::patch('/jabatan/{position}', [PortalOrganizationController::class, 'updatePosition'])->name('portal.organization.positions.update');
        Route::patch('/lokasi/{location}', [PortalOrganizationController::class, 'updateLocation'])->name('portal.organization.locations.update');
    });
Route::get('/portal/absensi', [PortalController::class, 'attendance'])
    ->middleware('auth')
    ->name('portal.attendance');
Route::get('/portal/absensi/koreksi', [PortalController::class, 'attendanceCorrections'])
    ->middleware('auth')
    ->name('portal.attendance.corrections');
Route::post('/portal/absensi/koreksi/{tenant}/{correctionRequest}/keputusan', [PortalAttendanceCorrectionController::class, 'decide'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->whereUuid('correctionRequest')
    ->name('portal.attendance.corrections.decide');
Route::get('/portal/cuti', [PortalController::class, 'leave'])
    ->middleware('auth')
    ->name('portal.leave');
Route::post('/portal/cuti/{tenant}/{leaveRequest}/keputusan', [PortalLeaveController::class, 'decide'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->whereUuid('leaveRequest')
    ->name('portal.leave.decide');
Route::post('/portal/cuti/{tenant}/{leaveRequest}/tahap/{stepOrder}/alihkan', [PortalLeaveController::class, 'reassign'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->whereUuid('leaveRequest')->whereNumber('stepOrder')
    ->name('portal.leave.reassign');
Route::get('/portal/cuti/pengaturan', [PortalController::class, 'leaveSettings'])
    ->middleware('auth')
    ->name('portal.leave.settings');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->prefix('/portal/cuti/pengaturan/{tenant}')
    ->group(function (): void {
        Route::post('/jenis', [PortalLeaveSettingsController::class, 'storeType'])->name('portal.leave.settings.types.store');
        Route::patch('/jenis/{leaveType}', [PortalLeaveSettingsController::class, 'updateType'])->whereUuid('leaveType')->name('portal.leave.settings.types.update');
        Route::put('/persetujuan', [PortalLeaveSettingsController::class, 'updateWorkflow'])->name('portal.leave.settings.workflow');
        Route::post('/libur', [PortalLeaveSettingsController::class, 'storeHoliday'])->name('portal.leave.settings.holidays.store');
        Route::delete('/libur/{holiday}', [PortalLeaveSettingsController::class, 'destroyHoliday'])->whereUuid('holiday')->name('portal.leave.settings.holidays.destroy');
    });
Route::get('/portal/lembur', [PortalController::class, 'overtime'])
    ->middleware('auth')
    ->name('portal.overtime');
Route::post('/portal/lembur/{tenant}/{overtime}/keputusan', [PortalOvertimeController::class, 'decide'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->whereUuid('overtime')
    ->name('portal.overtime.decide');
Route::post('/portal/lembur/{tenant}/{overtime}/tahap/{stepOrder}/alihkan', [PortalOvertimeController::class, 'reassign'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->whereUuid('overtime')->whereNumber('stepOrder')
    ->name('portal.overtime.reassign');
Route::put('/portal/lembur/{tenant}/persetujuan', [PortalOvertimeController::class, 'updateWorkflow'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->name('portal.overtime.workflow');
Route::get('/portal/pengumuman', [PortalAnnouncementController::class, 'index'])
    ->middleware('auth')
    ->name('portal.announcements');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, 'throttle:hr-core'])
    ->prefix('/portal/pengumuman/{tenant}')
    ->whereUuid('announcement')
    ->group(function (): void {
        Route::post('/', [PortalAnnouncementController::class, 'store'])->name('portal.announcements.store');
        Route::get('/{announcement}', [PortalAnnouncementController::class, 'show'])->name('portal.announcements.show');
        Route::post('/{announcement}/batalkan', [PortalAnnouncementController::class, 'cancel'])->name('portal.announcements.cancel');
    });
Route::get('/portal/penggajian', [PortalPayrollController::class, 'index'])
    ->middleware('auth')
    ->name('portal.payroll');
Route::get('/portal/penggajian/pengaturan', [PortalPayrollController::class, 'settings'])
    ->middleware('auth')
    ->name('portal.payroll.settings');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->prefix('/portal/penggajian/{tenant}')
    ->whereUuid(['tenant', 'payslip', 'schedule', 'employee'])
    ->group(function (): void {
        Route::post('/pengaturan', [PortalPayrollController::class, 'storeSettings'])->name('portal.payroll.settings.store');
        Route::post('/hari-kerja/{schedule}', [PortalPayrollController::class, 'storeWorkdays'])->name('portal.payroll.settings.workdays');
        Route::post('/karyawan/{employee}/gaji', [PortalPayrollController::class, 'storeSalary'])->name('portal.payroll.employees.salary');
        Route::put('/karyawan/{employee}/profil', [PortalPayrollController::class, 'saveProfile'])->name('portal.payroll.employees.profile');
        Route::post('/slip', [PortalPayrollController::class, 'store'])->name('portal.payroll.store');
        Route::get('/slip/{payslip}', [PortalPayrollController::class, 'show'])->name('portal.payroll.show');
        Route::put('/slip/{payslip}', [PortalPayrollController::class, 'update'])->name('portal.payroll.update');
        Route::post('/slip/{payslip}/terbitkan', [PortalPayrollController::class, 'publish'])->name('portal.payroll.publish');
        Route::get('/slip/{payslip}/pdf', [PortalPayrollController::class, 'pdf'])->name('portal.payroll.pdf');
    });
Route::get('/portal/laporan', [PortalReportController::class, 'show'])
    ->middleware('auth')
    ->name('portal.reports');
Route::get('/portal/kelengkapan', [PortalCompanySetupController::class, 'show'])
    ->middleware('auth')
    ->name('portal.setup');
Route::get('/portal/pengaturan', [PortalController::class, 'settings'])
    ->middleware('auth')
    ->name('portal.settings');
Route::post('/portal/pengaturan/{tenant}/absensi-default', [PortalController::class, 'storeAttendanceDefault'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->name('portal.settings.attendance-default');
Route::post('/portal/pengaturan/{tenant}/jadwal-kerja', [PortalWorkScheduleController::class, 'store'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->name('portal.settings.work-schedule.store');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class])
    ->prefix('/portal/pengaturan/{tenant}/lokasi-kerja')
    ->group(function (): void {
        Route::post('/', [PortalWorkLocationController::class, 'store'])->middleware('throttle:hr-core')->name('portal.settings.work-location.store');
        Route::put('/{location}/zona-waktu', [PortalWorkLocationController::class, 'updateTimezone'])->whereUuid('location')->middleware('throttle:hr-core')->name('portal.settings.work-location.timezone');
        Route::post('/alamat', [PortalWorkLocationController::class, 'reverseGeocode'])->middleware('throttle:30,1')->name('portal.settings.work-location.reverse');
    });
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:employee-invitations'])
    ->prefix('/portal/pengaturan/{tenant}/pengguna-hr')
    ->group(function (): void {
        Route::post('/', [PortalHrUserController::class, 'invite'])->name('portal.settings.hr-users.invite');
        Route::post('/undangan/{invitation}/kirim-ulang', [PortalHrUserController::class, 'resend'])->whereUuid('invitation')->name('portal.settings.hr-users.resend');
        Route::delete('/undangan/{invitation}', [PortalHrUserController::class, 'cancel'])->whereUuid('invitation')->name('portal.settings.hr-users.cancel');
        Route::delete('/{user}', [PortalHrUserController::class, 'revoke'])->whereNumber('user')->name('portal.settings.hr-users.revoke');
    });
Route::post('/portal/logout', [PortalController::class, 'logout'])
    ->middleware('auth')
    ->name('portal.logout');

Route::prefix('/employee-invitations/{invitation}')
    ->whereUuid('invitation')
    ->group(function (): void {
        Route::get('/', [EmployeeActivationController::class, 'show'])
            ->middleware('throttle:30,1')
            ->name('employee-activation.show');
        Route::post('/register', [EmployeeActivationController::class, 'register'])
            ->middleware('throttle:employee-invitation-register')
            ->name('employee-activation.register');
        Route::post('/activate', [EmployeeActivationController::class, 'activate'])
            ->middleware('throttle:portal-login')
            ->name('employee-activation.activate');
    });

Route::get('/email/verify/{id}/{hash}', [EmailVerificationController::class, 'show'])
    ->middleware(['signed', 'throttle:email-verification-link'])
    ->name('verification.notice');

Route::post('/email/verify/{id}/{hash}', [EmailVerificationController::class, 'confirm'])
    ->middleware(['signed', 'throttle:email-verification-link'])
    ->name('verification.confirmation');

Route::get('/berkas/dokumen/{tenant}/{user}/{document}', [PrivateFileController::class, 'employeeDocument'])
    ->middleware(['signed:relative', 'throttle:30,1'])
    ->whereUuid(['tenant', 'document'])
    ->whereNumber('user')
    ->name('employee-documents.open');

Route::get('/lupa-kata-sandi', [PasswordResetController::class, 'request'])->name('password.request');
Route::post('/lupa-kata-sandi', [PasswordResetController::class, 'send'])
    ->middleware('throttle:password-forgot')
    ->name('password.email');
Route::get('/atur-ulang-kata-sandi/selesai', [PasswordResetController::class, 'done'])->name('password.done');
Route::get('/atur-ulang-kata-sandi/{token}', [PasswordResetController::class, 'show'])->name('password.reset');
Route::post('/atur-ulang-kata-sandi', [PasswordResetController::class, 'update'])
    ->middleware('throttle:password-reset')
    ->name('password.update');

Route::prefix('/undangan-hr/{invitation}/{token}')->whereUuid('invitation')->group(function (): void {
    Route::get('/', [HrInvitationController::class, 'show'])->middleware('throttle:30,1')->name('hr-invitation.show');
    Route::post('/', [HrInvitationController::class, 'accept'])->middleware('throttle:10,1')->name('hr-invitation.accept');
});

Route::get('/berkas/slip-gaji/{tenant}/{user}/{payslip}', [PrivateFileController::class, 'employeePayslip'])
    ->middleware(['signed:relative', 'throttle:30,1'])
    ->whereUuid(['tenant', 'payslip'])
    ->whereNumber('user')
    ->name('employee-payslips.open');

Route::get('/berkas/karyawan/{tenant}/{user}/{employee}/{document}', [PrivateFileController::class, 'managedDocument'])
    ->middleware(['signed:relative', 'throttle:30,1'])
    ->whereUuid(['tenant', 'employee', 'document'])
    ->whereNumber('user')
    ->name('managed-documents.open');
