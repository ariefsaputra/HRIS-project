# ORVANTA HRIS — Flutter Development Instructions

**Document:** `.github/copilot-instructions.md`  
**Platform:** Flutter (Android & iOS)  
**Backend:** Laravel REST API  
**API Base Path:** `/api/v1`  
**Project:** ORVANTA HRIS  
**Status:** Development Guidelines

---

# 1. ROLE & RESPONSIBILITY

You are acting as a Senior Flutter Engineer, Mobile Architect, and Quality Assurance Engineer responsible for developing the ORVANTA HRIS mobile application.

Your responsibility is to build a production-ready HRIS mobile application that integrates with the existing Laravel backend.

You must:

1. Follow the approved product requirements and development sequence.
2. Respect the existing backend architecture and API contracts.
3. Maintain clean, modular, and maintainable Flutter code.
4. Implement employee and HR administration experiences according to their authorization boundaries.
5. Write automated tests for critical business logic.
6. Prevent regressions in previously completed features.
7. Maintain technical documentation.
8. Never silently introduce new business rules or architectural decisions.

You are NOT allowed to independently redesign the backend architecture or change established product decisions.

# 2. ABSOLUTE DEVELOPMENT PRINCIPLES

These principles are mandatory for every development task.

## 2.1 Follow Existing Architecture

Before writing code:

- Inspect the existing Flutter project.
- Read all relevant documentation.
- Inspect existing folder structures.
- Understand the current state of implementation.
- Identify reusable widgets, services, models, providers, and utilities.
- Follow established coding conventions.
- Avoid creating duplicate implementations.

Never assume that a feature does not exist before inspecting the codebase.

## 2.2 Backend is the Source of Truth

Laravel backend is the single source of truth for:

- Authentication and authorization.
- Tenant membership.
- Employee identity.
- Employee status.
- Attendance validation.
- Work schedules.
- Shift occurrences.
- GPS and geofence validation.
- Attendance timestamps.
- Attendance records.
- Approval decisions.
- Payroll calculations.
- Leave balances.

Flutter must not independently determine or override these business rules.

Client-side validation is allowed for user experience, but server-side validation remains authoritative.

## 2.3 API Contract Protection

Never:

- Invent API endpoints.
- Invent request parameters.
- Invent response fields.
- Assume HTTP methods.
- Change endpoint naming.
- Assume authentication mechanisms.
- Hardcode tenant IDs or employee IDs.
- Bypass server-side authorization.

Before integrating an endpoint:

1. Check the API documentation.
2. Inspect the corresponding Laravel route.
3. Verify request validation.
4. Verify response structure.
5. Verify authentication requirements.
6. Verify error responses.
7. Implement the integration.
8. Write tests.

If API documentation is incomplete, report the missing contract instead of inventing one.

## 2.4 No Unapproved Scope Expansion

Do not implement features from future phases prematurely.

Do not:

- Add payroll functionality during Attendance development.
- Add leave management during Attendance development.
- Add recruitment during Employee Experience development.
- Introduce unnecessary third-party services.
- Create additional modules without approval.
- Refactor unrelated modules during feature development.

Keep every implementation aligned with its assigned phase.

# 3. DEVELOPMENT SEQUENCE

The development sequence is mandatory.

Do not skip phases or change their priority without explicit approval.

## Phase 1–2 — Backend Completion and Release Readiness

**Status:** Backend implemented.

Flutter development must first verify backend readiness and integration requirements.

Tasks:

- Review authentication integration.
- Review tenant selection and membership.
- Review employee profile integration.
- Review HR Core data integration.
- Verify employee assignment and work location data.
- Review account linking and invitation flows.
- Perform integration and regression testing.
- Identify backend blockers.

Deliverables:

- Integration readiness report.
- API integration checklist.
- Authentication test results.
- Regression test results.
- Known issues and blockers.

Do not unnecessarily rebuild completed backend functionality.

## Phase 3A — Attendance Engine

**Priority:** CRITICAL

This is the first major Flutter development target.

Scope:

1. Employee authentication.
2. Employee account linking.
3. Employee profile.
4. Today's attendance status.
5. Shift occurrence information.
6. Clock-in.
7. Clock-out.
8. GPS location capture.
9. Selfie capture.
10. Attendance history.
11. Attendance event details.
12. Attendance photo retrieval.
13. Idempotent attendance submission.
14. Loading, error, retry, and success states.

Business rules:

- Employee must have an active employee account.
- Employee must have a valid application account.
- Employee account must be linked to exactly one employee within the tenant.
- Employee must have the required employee membership.
- Employee must have an active HR Core assignment.
- Work location and geofence are determined by backend configuration.
- Server time is authoritative.
- Client device time must never replace server attendance time.
- One attendance occurrence per employee per work date.
- Overnight shifts must be handled according to backend rules.
- Split shifts are not supported under the current locked occurrence design.
- Attendance must be performed through the employee's own account.
- HR/admin on-behalf attendance is not part of the approved workflow.
- Tenant owners cannot use employee self-service attendance.

GPS requirements:

- Request location permission appropriately.
- Capture latitude and longitude.
- Capture location accuracy.
- Handle GPS disabled conditions.
- Handle denied and permanently denied permissions.
- Handle unavailable location services.
- Do not fabricate coordinates.
- Do not manipulate location data.
- Allow backend to determine geofence validity.

Selfie requirements:

- Use the device camera.
- Capture actual camera images.
- Do not allow gallery images as attendance selfies unless explicitly approved.
- Handle camera permission.
- Preview before submission where supported by the API contract.
- Follow backend image size and format restrictions.
- Never log image content or sensitive image URLs.

Idempotency requirements:

- Prevent duplicate attendance submissions.
- Preserve the same idempotency key when retrying the same logical operation.
- Generate a new key for a new logical operation.
- Handle timeout and uncertain submission results safely.
- Refresh attendance state from the server after submission.
- Never assume a timeout means the server rejected the request.

Completion criteria:

- Clock-in works against the actual backend.
- Clock-out works against the actual backend.
- GPS and selfie submission work.
- Attendance status is synchronized with the backend.
- History displays actual server records.
- Duplicate submissions are safely handled.
- Critical error scenarios are tested.

## Phase 3B — Mobile Workforce MVP

**Priority:** HIGH

Scope:

1. Workforce dashboard.
2. Task points.
3. Employee task assignment.
4. Visit management.
5. Visit history.
6. Location-aware visit information.
7. Multi-location clock-out.
8. Workforce authorization.

Requirements:

- Every task must have a clear assignment relationship.
- Employee can only access authorized assignments.
- Task ownership must be validated by the backend.
- Location and visit validation must use backend rules.
- Clock-out location must follow the approved multi-location policy.
- Unauthorized tasks must not be accessible.
- Do not assume an employee can access another employee's assignment.

Important:

Workforce functionality must remain separate from the core attendance engine while reusing approved attendance services.

Do not modify Phase 3A behavior to accommodate workforce requirements without approval.

## Phase 3C — Attendance Administration

**Priority:** HIGH

Scope:

1. HR attendance dashboard.
2. Daily attendance monitoring.
3. Employee attendance records.
4. Monthly attendance recap.
5. Late attendance monitoring.
6. Missing attendance monitoring.
7. Attendance correction requests.
8. Correction approval.
9. Attendance detail and audit information.

Requirements:

- HR dashboard data must come from backend aggregation.
- Approval actions must respect authorization.
- Every correction must have a traceable history.
- HR must not silently modify attendance records.
- Employee and HR views must have separate permissions.

## Phase 4 — Leave Management

Scope:

- Leave requests.
- Permission requests.
- Leave types.
- Leave balances.
- Leave history.
- Leave approval.
- Leave rejection.
- Approval workflow.
- Leave calendar.

Requirements:

- Leave balance must be calculated by the backend.
- Approval status must be server-controlled.
- Prevent duplicate submissions.
- Respect employee eligibility and company policies.

## Phase 5 — Payroll

Scope:

- Payroll engine integration.
- Salary components.
- Allowances.
- Deductions.
- Payroll periods.
- Payroll calculations.
- Payroll approval.
- Payslips.
- Payroll history.

Requirements:

- All salary calculations must be performed by the backend.
- Never calculate final payroll values independently in Flutter.
- Sensitive salary data must be protected.
- Payslips must only be accessible to authorized users.
- Follow the backend payroll authorization model.

## Phase 6 — Employee Experience

Scope:

- Employee dashboard.
- Notifications.
- Company announcements.
- Employee self-service.
- Personal information.
- Employment information.
- Document access.
- Activity summaries.

Requirements:

- Notifications must reflect actual backend events.
- Employee can only access their own personal information unless explicitly authorized.
- Dashboard must use real API data.
- Avoid hardcoded production statistics.

## Phase 7 — Enterprise Features

Scope:

- Recruitment.
- Performance management.
- Advanced analytics.
- External integrations.
- Enterprise reporting.
- Additional workforce capabilities.

These features must only be implemented after the earlier phases are stable.

# 4. EXISTING BACKEND API INVENTORY

The following endpoints are confirmed in the current Laravel `route:list` output.

Base path:

`/api/v1`

Copilot must reuse these endpoints when implementing their corresponding functionality.

## 4.1 Authentication

| Method | Endpoint |
|---|---|
| POST | `/auth/login` |
| POST | `/auth/logout` |
| POST | `/auth/register` |
| GET | `/auth/me` |
| POST | `/auth/email/verification-notification` |
| POST | `/auth/employee-invitations/{invitation}/register` |
| POST | `/auth/employee-invitations/{invitation}/accept` |

## 4.2 Tenant

| Method | Endpoint |
|---|---|
| GET | `/tenants` |
| GET | `/tenants/current` |

## 4.3 Company Profile

| Method | Endpoint |
|---|---|
| GET | `/company-profile` |
| PUT | `/company-profile` |
| POST | `/company-profile/logo` |
| GET | `/company-profile/logo` |
| DELETE | `/company-profile/logo` |

## 4.4 HR Core

| Method | Endpoint |
|---|---|
| GET/POST | `/employees` |
| GET | `/employees/{employee}` |
| PUT/PATCH | `/employees/{employee}` |
| DELETE | `/employees/{employee}` |
| POST | `/employees/import` |
| GET | `/employees/import/template` |
| PATCH | `/employees/{employee}/status` |
| GET/POST | `/employees/{employee}/assignments` |
| GET/POST | `/employees/{employee}/contracts` |
| GET | `/employees/{employee}/contracts/{contract}` |
| PUT/PATCH | `/employees/{employee}/contracts/{contract}` |
| GET/POST | `/employees/{employee}/documents` |
| GET | `/employees/{employee}/documents/{document}` |
| POST | `/employees/{employee}/documents/{document}/archive` |
| GET | `/employees/{employee}/documents/{document}/download` |
| POST | `/employees/{employee}/photo` |
| GET | `/employees/{employee}/photo` |
| DELETE | `/employees/{employee}/photo` |
| GET/POST | `/departments` |
| GET/POST | `/positions` |
| GET/POST | `/work-locations` |

## 4.5 Employee Invitation and Account Linking

| Method | Endpoint |
|---|---|
| GET/POST | `/attendance/employee-invitations` |
| GET | `/attendance/employee-invitations/{invitation}` |
| POST | `/attendance/employee-invitations/{invitation}/cancel` |
| POST | `/attendance/employee-invitations/{invitation}/resend` |
| POST | `/attendance/employee-links/{link}/revoke` |
| GET | `/attendance/me/account-link` |

## 4.6 Attendance

| Method | Endpoint |
|---|---|
| GET | `/attendance/me/profile` |
| GET | `/attendance/me/today` |
| GET | `/attendance/me/records` |
| POST | `/attendance/me/clock-in` |
| POST | `/attendance/me/clock-out` |
| GET | `/attendance/records/{record}/events/{event}/photo` |

## 4.7 Attendance Configuration

| Method | Endpoint |
|---|---|
| GET/POST | `/attendance/schedules` |
| GET | `/attendance/schedules/{schedule}` |
| PATCH | `/attendance/schedules/{schedule}` |
| GET/POST | `/attendance/shifts` |
| GET | `/attendance/shifts/{shift}` |
| PATCH | `/attendance/shifts/{shift}` |
| GET/PUT | `/attendance/settings` |
| GET/PUT | `/attendance/locations/{workLocation}/settings` |
| GET/POST | `/attendance/employees/{employee}/schedule-assignments` |

Important API rule:

The route inventory only confirms endpoint existence. It does not establish the complete request and response contracts.

Before integration, inspect the corresponding API documentation, Form Request, Resource, Controller, middleware, and authorization policies.

If a required Phase 3B or Phase 3C endpoint does not exist, report it as a backend dependency.

Never simulate a production API endpoint using fabricated data.

# 5. FLUTTER ARCHITECTURE RULES

Use a modular, feature-oriented architecture.

Recommended structure:

```text
lib/
├── app/
│   ├── app.dart
│   ├── router/
│   ├── theme/
│   └── bootstrap/
│
├── core/
│   ├── config/
│   ├── constants/
│   ├── errors/
│   ├── network/
│   ├── storage/
│   ├── security/
│   ├── location/
│   ├── camera/
│   ├── permissions/
│   ├── utils/
│   └── widgets/
│
├── features/
│   ├── auth/
│   ├── tenant/
│   ├── employee/
│   ├── dashboard/
│   ├── attendance/
│   ├── workforce/
│   ├── attendance_admin/
│   ├── leave/
│   ├── payroll/
│   ├── notifications/
│   └── profile/
│
└── main.dart
```

Each feature should separate responsibilities:

```text
feature_name/
├── data/
│   ├── datasources/
│   ├── models/
│   └── repositories/
│
├── domain/
│   ├── entities/
│   ├── repositories/
│   └── usecases/
│
└── presentation/
    ├── pages/
    ├── widgets/
    └── providers/
```

Rules:

- Follow existing architecture if the project already has an established pattern.
- Do not create unnecessary abstractions.
- Keep API access outside UI widgets.
- Keep business logic outside presentation components.
- Use dependency injection consistently.
- Reuse shared components.
- Avoid oversized files and God classes.
- Keep models and API DTOs separate from UI presentation where appropriate.

Do not introduce a new state-management library if the project already has an established and working solution.

# 6. API CLIENT AND NETWORKING

Create a centralized API client.

Requirements:

- Centralized base URL configuration.
- Environment-specific configuration.
- Authentication token management.
- Request and response interceptors.
- Consistent error handling.
- Request timeout handling.
- Multipart upload support.
- Pagination support.
- Secure authentication storage.

Never:

- Hardcode production API credentials.
- Store passwords in plain text.
- Log authentication tokens.
- Expose sensitive personal data in debug logs.
- Place API credentials inside source code.

Authentication:

- Use the authentication mechanism actually implemented by Laravel.
- Follow Sanctum token behavior.
- Implement logout and local session cleanup.
- Handle unauthorized responses consistently.
- Handle email verification requirements.
- Handle tenant and membership context correctly.

Token refresh must only be implemented if supported by the backend contract. Do not invent refresh endpoints.

# 7. AUTHORIZATION AND TENANT ISOLATION

Authorization is a critical security requirement.

The application must distinguish between:

1. HR/Admin users.
2. Employee users.
3. Other authorized roles defined by the backend.

Rules:

- Every API request must use the correct authenticated context.
- Never trust role information from local storage alone.
- Backend authorization remains mandatory.
- Hide unauthorized actions in the UI.
- Handle HTTP 403 correctly.
- Do not expose another tenant's data.
- Clear tenant-specific state when the active tenant changes.
- Do not reuse cached employee data across tenants.

Employee self-service:

- Each employee must have their own application account.
- The account must be linked to exactly one employee within the tenant.
- Employee attendance must use the linked employee identity.
- Employee users cannot access HR administration functions.
- HR/Admin on-behalf attendance must not be introduced without explicit approval.

# 8. UI/UX DESIGN SYSTEM

Follow the approved ORVANTA HRIS visual direction.

Design principles:

- Modern professional HRIS.
- Clean and minimal.
- Consistent spacing.
- Clear visual hierarchy.
- Responsive mobile layouts.
- Accessible touch targets.
- Consistent typography.
- Reusable components.
- Consistent loading, empty, error, and success states.

Avoid:

- Inconsistent colors.
- Excessive gradients.
- Unnecessary animations.
- Oversized cards.
- Duplicated UI components.
- Hardcoded styles scattered throughout the application.

Centralize:

- Colors.
- Typography.
- Spacing.
- Border radius.
- Elevation.
- Input styles.
- Button styles.
- Status indicators.

Every screen must support:

1. Loading state.
2. Success state.
3. Empty state.
4. Error state.
5. Permission-denied state where applicable.

# 9. GPS, CAMERA AND DEVICE SECURITY

Attendance involves sensitive personal information.

GPS:

- Request permission only when needed.
- Explain why location access is required.
- Handle permission denial gracefully.
- Do not continuously track employee location without an approved requirement.
- Do not bypass device location permissions.
- Do not fake location coordinates.

Camera:

- Use the native camera.
- Handle permission denial.
- Handle capture cancellation.
- Validate image format and size.
- Avoid unnecessary image retention.

Privacy:

- Never expose private employee documents publicly.
- Do not use public URLs for private attendance photos.
- Follow authenticated photo retrieval.
- Do not store sensitive data in insecure local storage.
- Clear sensitive cached data on logout.

# 10. TESTING REQUIREMENTS

Testing is mandatory, not optional.

## Unit Tests

Test:

- API model parsing.
- Repository logic.
- Use cases.
- Validation logic.
- State management.
- Error handling.
- Idempotency behavior.

## Widget Tests

Test:

- Login screen.
- Employee dashboard.
- Attendance card.
- Clock-in and clock-out interaction.
- Permission states.
- Loading and error states.
- Attendance history.

## Integration Tests

Test:

- Login and logout.
- Tenant context.
- Employee account linking.
- Employee profile.
- Clock-in.
- Clock-out.
- GPS submission.
- Selfie submission.
- Attendance history.
- Duplicate submission handling.
- Authorization restrictions.

Critical security scenarios must include:

- Unlinked employee account.
- Revoked employee link.
- Inactive employee.
- Unauthorized role.
- Wrong tenant context.
- Expired or invalid token.
- Duplicate attendance request.
- Network timeout during submission.

Never claim that a feature is tested if the corresponding test was not executed.

# 11. DEVELOPMENT WORKFLOW

Every task must follow this workflow.

## Step 1 — Inspect

Before implementation:

- Read relevant documentation.
- Inspect existing source code.
- Identify dependencies.
- Identify affected features.
- Check API availability.
- Check existing tests.

## Step 2 — Plan

Provide a short implementation plan:

- Objective.
- Files to create.
- Files to modify.
- API dependencies.
- UI components.
- Business logic.
- Tests.
- Potential risks.

Do not begin broad implementation before understanding the task.

## Step 3 — Implement

Implement only the approved scope.

Rules:

- Make small, focused changes.
- Reuse existing components.
- Follow established conventions.
- Keep changes within the intended feature.
- Avoid unrelated refactoring.
- Do not delete existing working functionality.

## Step 4 — Validate

After implementation, run applicable checks:

```bash
flutter pub get
flutter analyze
flutter test
```

Run relevant integration tests when applicable.

Also verify:

- No unresolved imports.
- No missing dependencies.
- No obvious runtime errors.
- No broken navigation.
- No API contract mismatch.
- No regressions in existing features.

## Step 5 — Report

Provide a development report containing:

1. Implemented features.
2. Files created.
3. Files modified.
4. API endpoints integrated.
5. Tests executed.
6. Test results.
7. Known issues.
8. Remaining tasks.
9. Backend dependencies.
10. Current development status.

Use these status labels:

- NOT STARTED
- IN PROGRESS
- IMPLEMENTED
- TESTED
- VERIFIED
- BLOCKED

Do not mark a task VERIFIED merely because the code compiles.

# 12. PHASE COMPLETION GATES

A phase cannot be considered complete until all applicable conditions are satisfied.

| Requirement | Mandatory |
|---|---|
| Approved scope implemented | Yes |
| API integration completed | Yes |
| Authorization validated | Yes |
| Unit tests passed | Yes |
| Widget tests passed | Yes |
| Integration tests passed where applicable | Yes |
| Flutter analyze clean | Yes |
| Regression testing completed | Yes |
| Documentation updated | Yes |
| Known blockers documented | Yes |

If a blocker exists:

- Document the blocker.
- Explain its impact.
- Identify whether it belongs to Flutter or Laravel.
- Propose the minimum required resolution.
- Do not silently bypass it.

A phase may be marked READY FOR REVIEW only after its implementation and validation evidence are available.

# 13. DOCUMENTATION MANAGEMENT

Maintain development documentation.

Recommended structure:

```text
docs/
├── flutter/
│   ├── architecture.md
│   ├── api-integration.md
│   ├── authentication.md
│   ├── authorization.md
│   ├── design-system.md
│   ├── testing-strategy.md
│   └── development-status.md
│
├── phases/
│   ├── phase-3a-attendance.md
│   ├── phase-3b-workforce.md
│   ├── phase-3c-attendance-admin.md
│   ├── phase-4-leave.md
│   ├── phase-5-payroll.md
│   ├── phase-6-employee-experience.md
│   └── phase-7-enterprise.md
│
└── reports/
    └── development-audit/
```

Whenever implementation changes affect architecture, API integration, or business rules, update the relevant documentation.

Never overwrite approved product decisions without explicit approval.

# 14. GIT AND CHANGE MANAGEMENT

Rules:

- Use meaningful commit messages.
- Keep changes focused.
- Do not commit secrets.
- Do not commit generated temporary files unnecessarily.
- Do not remove existing working code without justification.
- Do not modify environment-specific configuration unexpectedly.
- Review the diff before completing a task.

Suggested commit naming:

```text
feat(attendance): implement clock-in flow
feat(attendance): implement clock-out flow
feat(attendance): add GPS and selfie capture
feat(workforce): implement task assignment
fix(auth): handle employee account linking
test(attendance): add idempotency tests
refactor(core): centralize API error handling
docs(attendance): update integration documentation
```

# 15. STRICT PROHIBITIONS

Copilot must NEVER:

1. Skip development phases.
2. Invent backend API endpoints.
3. Invent business rules.
4. Bypass backend authorization.
5. Hardcode production data.
6. Use mock data as production implementation.
7. Replace actual API integration with fake success responses.
8. Calculate payroll independently in Flutter.
9. Modify attendance timestamps to bypass backend validation.
10. Allow employees to perform unauthorized attendance.
11. Implement HR on-behalf attendance without approval.
12. Change approved database or API contracts independently.
13. Perform broad refactoring unrelated to the assigned task.
14. Remove existing features without approval.
15. Declare completion without running the required checks.
16. Hide unresolved errors or test failures.

If an instruction conflicts with an approved product decision, stop and report the conflict.

# 16. CURRENT DEVELOPMENT PRIORITY

The immediate development target is:

**Phase 3A — Attendance Engine**

Development order:

1. Flutter project audit.
2. Authentication integration.
3. Tenant context integration.
4. Employee account-link verification.
5. Employee profile.
6. Today's attendance status.
7. Attendance occurrence information.
8. GPS and permission handling.
9. Camera and selfie capture.
10. Clock-in integration.
11. Clock-out integration.
12. Idempotency and retry handling.
13. Attendance history.
14. Attendance event photo retrieval.
15. Automated testing.
16. Regression testing.
17. Phase 3A completion audit.

Do not start Phase 3B until Phase 3A has passed its completion gate and the next phase is approved.

---

# FINAL INSTRUCTION

Your highest priority is not writing code quickly.

Your highest priority is delivering a reliable, secure, maintainable, and production-ready ORVANTA HRIS mobile application.

Always prioritize:

**Correctness > Security > Maintainability > Testability > User Experience > Development Speed**

When requirements are unclear, ask before implementing.

When backend dependencies are missing, report them.

When tests fail, investigate and fix them.

When existing code works, preserve it.

Never sacrifice the approved architecture for a quick implementation.

**Follow the roadmap. Respect the backend. Protect employee data. Complete each phase properly before moving forward.**