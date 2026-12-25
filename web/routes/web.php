<?php

use App\Http\Controllers\Api\V1\EmailVerificationController;
use App\Http\Controllers\EmployeeActivationController;
use App\Http\Controllers\HrInvitationController;
use App\Http\Controllers\PasswordResetController;
use App\Http\Controllers\PortalAttendanceCorrectionController;
use App\Http\Controllers\PortalController;
use App\Http\Controllers\PortalEmployeeController;
use App\Http\Controllers\PortalEmployeeInvitationController;
use App\Http\Controllers\PortalHrUserController;
use App\Http\Controllers\PortalLeaveController;
use App\Http\Controllers\PortalLeaveSettingsController;
use App\Http\Controllers\PortalOvertimeController;
use App\Http\Controllers\PortalWorkLocationController;
use App\Http\Controllers\PrivateFileController;
use App\Http\Middleware\EnsureTenantOwner;
use App\Http\Middleware\ResolvePortalEmployeeTenant;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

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
            Route::patch('/{employee}', [PortalEmployeeController::class, 'update'])->whereUuid('employee')->name('portal.employees.update');
            Route::patch('/{employee}/status', [PortalEmployeeController::class, 'updateStatus'])->whereUuid('employee')->name('portal.employees.status');
            Route::delete('/{employee}', [PortalEmployeeController::class, 'destroy'])->whereUuid('employee')->name('portal.employees.destroy');
            Route::post('/{employee}/lokasi-tambahan', [PortalEmployeeController::class, 'assignAdditionalLocation'])->whereUuid('employee')->name('portal.employees.additional-location');
            Route::delete('/{employee}/lokasi-tambahan/{assignment}', [PortalEmployeeController::class, 'archiveAdditionalLocation'])->whereUuid('employee')->whereUuid('assignment')->name('portal.employees.additional-location.archive');
            Route::put('/{employee}/saldo-cuti/{leaveType}/{year}', [PortalLeaveSettingsController::class, 'allocate'])->whereUuid(['employee', 'leaveType'])->whereNumber('year')->name('portal.employees.leave-balance');
            Route::post('/{employee}/akun/nonaktifkan', [PortalEmployeeInvitationController::class, 'suspend'])->whereUuid('employee')->name('portal.employees.account.suspend');
            Route::post('/{employee}/akun/aktifkan', [PortalEmployeeInvitationController::class, 'restore'])->whereUuid('employee')->name('portal.employees.account.restore');
            Route::middleware('throttle:employee-invitations')->whereUuid(['employee', 'invitation'])->group(function (): void {
                Route::post('/{employee}/undangan', [PortalEmployeeInvitationController::class, 'store'])->name('portal.employees.invitations.store');
                Route::post('/{employee}/undangan/{invitation}/kirim-ulang', [PortalEmployeeInvitationController::class, 'resend'])->name('portal.employees.invitations.resend');
                Route::delete('/{employee}/undangan/{invitation}', [PortalEmployeeInvitationController::class, 'cancel'])->name('portal.employees.invitations.cancel');
            });
        });
    });
Route::get('/portal/organisasi', [PortalController::class, 'organization'])
    ->middleware('auth')
    ->name('portal.organization');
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
Route::get('/portal/penggajian', [PortalController::class, 'payroll'])
    ->middleware('auth')
    ->name('portal.payroll');
Route::get('/portal/laporan', [PortalController::class, 'reports'])
    ->middleware('auth')
    ->name('portal.reports');
Route::get('/portal/pengaturan', [PortalController::class, 'settings'])
    ->middleware('auth')
    ->name('portal.settings');
Route::post('/portal/pengaturan/{tenant}/absensi-default', [PortalController::class, 'storeAttendanceDefault'])
    ->middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class, 'throttle:hr-core'])
    ->name('portal.settings.attendance-default');
Route::middleware(['auth', ResolvePortalEmployeeTenant::class, EnsureTenantOwner::class])
    ->prefix('/portal/pengaturan/{tenant}/lokasi-kerja')
    ->group(function (): void {
        Route::post('/', [PortalWorkLocationController::class, 'store'])->middleware('throttle:hr-core')->name('portal.settings.work-location.store');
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
