# ORVANTA HRIS

Flutter application for ORVANTA HRIS.

## Current status

The login screen submits credentials through the existing authentication flow.
"Lupa kata sandi?" requests a reset link by email; the new password is set on the
web page behind that link. "Ubah Kata Sandi" in the account tab changes it in the
app. The tenant-code action shows an unavailable message. Users with multiple tenants choose one after login; to
switch, they log out and log in again. Screens that block entry offer logout.
Clearing "Ingat saya" keeps the session only until the app process ends. When the
server rejects the session token, the app returns to the login screen.

Owner and HR can create one employee using `POST /api/v1/employees`. Email is
required by the form for future invitations, but creation does not create an
account or send an invitation. Invitation delivery is held until a working
recipient URL is available. If submission times out or returns an invalid
response, check the employee list; if the record is not found, contact an
administrator before trying again.
Owner and HR can browse and search the selected tenant's paginated employee
list and view employee profiles, private photos and assignment history.
In an employee profile, open Lainnya, then Jadwal, to give that employee their
own work schedule with a start and optional end date.
The profile defaults to its current HR-assignment location, read from the server.
Its location status does not establish attendance eligibility. Multiple
simultaneous locations can be recorded but do not yet apply when clocking in.
Existing schedule assignments cannot be edited in the app, and the history does
not determine the current shift.
Phone and email actions open the device's external apps when contact details
and an appropriate app are available. Owners can edit profile name and contact
fields; HR cannot edit them. A timeout or invalid update response requires
returning to the profile and checking server data before trying again.
The Active filter uses the backend status; the Nonactive filter is disabled
until its status mapping is approved. Office and field categories and location
counts are not supported in this list. Contract history and document metadata are
available read-only; document downloads and batch import remain unavailable.
Owner and HR can browse and search paginated department and position lists.
Organization changes remain owner-only and are not available in the app.

The employee dashboard reads server-resolved attendance status and the work
date from `GET /api/v1/attendance/me/today` for the selected tenant. A shift
name is shown only when the server returns a materialized occurrence. The
attendance button opens the attendance screen when the server permits an action.
The status reloads when the app returns to the foreground, and the history
shortcut opens the attendance history. Announcements and the other feature
shortcuts remain unavailable.

Announcements with a start time are written to the employee's Google Calendar on
Android. This runs when the app opens or returns to the foreground, not in the
background. Android asks for calendar permission once, at the first event; the
announcement list shows the status and a button to allow it later. The app uses
the phone calendar of the Google account that matches the HRIS email, or the
first synced Google account. It adds the reminder chosen by the sender, uses one
hour when no end time is set, and removes an event cancelled before its start.
Events that the employee deletes are not added again. Events stay after logout.
iOS is not supported.

Employees receive Android push notifications for announcements, reminders, leave
and overtime decisions, and published payslips. The app asks for permission after
login and registers the phone with the server. Tapping a notification opens its
screen; while the app is open, a bar with "Buka" is shown instead. Owners receive
push only when a leave or overtime request awaits their decision. HR phones are
not registered, and neither are sessions without "Ingat saya". Logging
out removes the registration only when the server is reachable. iOS is not
supported; the Firebase packages raise its minimum version to 15.

Employees can submit, follow, and cancel their own pending leave and overtime
requests from the dashboard. Leave is counted in calendar days, as the server
does, and the remaining balance is shown for balance-tracked types. Overtime is
entered in the device's timezone and sent with an explicit offset; an end time
earlier than the start time means the next day. If the result of a submission is
unknown, check the request list before sending it again.

The employee attendance screen reads the server's current attendance status
and work date. Recorded clock-in/out times are shown on the dashboard and
attendance screen in the device's timezone; the server's work date remains in
the location timezone. When permitted by the server, employees can clock in or out
with a camera selfie and a GPS reading. A selfie is previewed before
submission; the temporary camera file is removed after reading. Attendance
history and its latest available photo per record are read from the selected
tenant's API; photo access is authenticated. Correction requests and monthly
recaps are not available.

After the selfie, a location screen shows the employee's position, the work
location area, the distance and the GPS accuracy before anything is sent. The
area comes from `geofence` in `GET /attendance/me/today`; when it is missing
(for example on an older server) the distance is not shown and the server
decides. A location older than 60 seconds is read again before submission. The
map uses the same provider as the location form below and works on Android and
iOS only; when it cannot load, the text details and submission still work.
Opening the map sends the viewed area and IP address to that provider.

When the server reports an outside-geofence location, the employee must enter
a reason to submit a new clock command. The server records the actual GPS
validation result and reason; other attendance requirements still apply.

An uncertain clock submission can be retried while the screen remains open,
using the same key, location and selfie. Only a secure pending marker is retained
across app restarts or logout, not the selfie or GPS. When the attendance screen
opens with a marker left behind, the app reads the current status from the
server, clears the marker, and lets the server status decide which action is
available. Nothing is resubmitted automatically, and the server rejects a
second punch for the same occurrence. If the status cannot be read, the marker
stays and the employee can check again with "Periksa status ke server".
Android or iOS device testing and
end-to-end testing against the backend are still required.

The employee account screen shows the available account and tenant details.
"Profil Saya" shows the employee's own record from the server.

The admin dashboard loads active employee counts and, after manual period
selection, recorded clock-ins, pending leave requests by start date, and
published payslips. The report date is the end of the selected range and the
payroll month is that date's month. The activity panel shows today's attendance,
the latest requests, and the 30-day agenda from
`GET /api/v1/reports/dashboard/activity`.

Under Pengaturan, owners manage company holidays and HR users. HR can only view
holidays.
The reports screen also displays these aggregates for a manually selected period.
The admin attendance screen lists recorded clock-ins for a manually selected
local work date. An empty list does not imply absence.
Owner and HR can browse leave requests with employee identity; approval remains
unavailable in the app.
Owner and HR can also browse planned overtime requests in UTC; approval and
other changes remain unavailable.
The settings menu links to work configuration, employee list, and
the read-only company profile and attendance policy. Other settings categories
are not yet available. The backend creates an empty profile or default
attendance policy on read if absent.
Owner and HR can read and append effective-dated company attendance defaults
from the work-configuration screen. The screen loads eligible locations,
attendance timezones, weekly schedules, and shifts from the selected tenant's
API. Saving creates a new server version; it does not edit past versions.
During editing, owner and HR can create a location with geofence coordinates,
then configure its IANA timezone, create a fixed shift without breaks, and
create a seven-day schedule using one shift for its selected working days.
The location form can open a vector map on Android and iOS. The map comes from
OpenFreeMap (no key, commercial use allowed, no uptime guarantee) unless
`OVERPASS_BASE_URL` is set. Tap the
map or pan and choose its center, or request a one-time device GPS fix and
optionally choose a nearby named place. Confirm the coordinates before saving.
GPS requires foreground location permission; manual coordinates remain available.
MapLibre's attribution control must remain visible. Map requests send the viewed
area and IP address to the map provider.

Place lookup requires an Overpass API URL, including its key, supplied at build
time: `--dart-define=OVERPASS_BASE_URL=https://api.overpass.ch/v1/YOUR_API_KEY`
(HTTPS only). The GPS coordinates and optional name filter are sent to it only
after a GPS fix and when the user presses the search button. The same base URL
loads `/maps/styles/light.json`; it requires a key and plan with Maps access.
Place lookup additionally requires Overpass query access; a Maps-only key
cannot run queries. Without the URL, search is unavailable and the map uses OpenFreeMap.
Keys embedded in the app can be extracted; use restricted keys and quotas, or
an appropriate proxy. Overpass free plans prohibit commercial use.
MapLibre 0.25 requires JDK 21 for Android builds. Map and
GPS need testing on actual devices with a valid key.

For iOS Swift Package Manager builds, set `BYPASS_PERMISSION_LOCATION_ALWAYS=1`
in the build environment to build the plugin without background-location support.
The user supplies the location, times, tolerances, and working days. Existing
geofenced locations without an attendance timezone can also be completed.
Other shift types, breaks, per-day shifts, and editing incomplete geofences are
not available in this setup form. If a create request has an uncertain result,
return to the screen and inspect the reloaded server data before trying again.
After saving a default, the screen reloads the server overview; if the request
times out or that reload fails, further default saves are blocked on the screen
until the result can be checked. The overview shows the active and nearest
upcoming versions, so a later successfully created version may not appear in
the summary immediately; its effective date is shown in the confirmation.
Attendance fallback uses these defaults when an employee has no explicit location
or schedule assignment, including employees without an HR assignment. Employee-specific
schedules are assigned from the employee profile.
Owner and HR can list payroll payslips, including draft and published snapshots.
Payslip management and PDF downloads remain unavailable in the app.
Dashboard summary cards open the corresponding employee, attendance, leave,
and payroll screens. The employee card applies the active filter. Attendance,
leave and payroll do not apply the dashboard report period automatically.

## Development

The project requires a Dart SDK compatible with the constraint in
`pubspec.yaml`. Run `flutter analyze` and `flutter test` to check the project.
On Windows, Flutter plugin setup may require Windows Developer Mode for symlinks.

## Rilis Android

Build rilis menolak berjalan tanpa kunci rilis, `google-services.json`, dan alamat
API `https://`.

1. Buat kunci sekali saja, di luar folder repo. Simpan cadangan file dan kata
   sandinya; pembaruan aplikasi harus memakai kunci yang sama.

   ```powershell
   keytool -genkeypair -v -keystore C:\kunci\orvanta-release.jks -alias orvanta -keyalg RSA -keysize 4096 -validity 10000
   ```

2. Buat `mobile/android/key.properties`. File ini diabaikan Git. Gunakan garis
   miring biasa pada path.

   ```properties
   storeFile=C:/kunci/orvanta-release.jks
   storePassword=KATA_SANDI
   keyAlias=orvanta
   keyPassword=KATA_SANDI
   ```

3. Unduh `google-services.json` dari Firebase Console (**Project settings > General
   > Your apps**) dan taruh di `mobile/android/app/`. File ini diabaikan Git karena
   repo ini publik. Build debug tanpa file ini tetap jalan, tetapi tanpa push
   notification.

4. Naikkan `version` di `pubspec.yaml`, lalu build dari folder `mobile`.
   `OVERPASS_BASE_URL` opsional; tanpa itu peta memakai OpenFreeMap dan
   pencarian tempat mati.

   ```powershell
   flutter build apk --release --dart-define=API_BASE_URL=https://ALAMAT_API/api/v1 --dart-define=OVERPASS_BASE_URL=https://api.overpass.ch/v1/KEY
   ```

   Hasilnya di `build/app/outputs/flutter-apk/app-release.apk`. Untuk Play
   Store, ganti `apk` dengan `appbundle`.
