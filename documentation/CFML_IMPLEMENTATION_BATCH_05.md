# CareBridge HIS — CFML Implementation Batch 05

**Batch:** 05 — Appointments and Patient Flow  
**Baseline:** `cb_his_v0.4.0.zip` (Batch 04 Patient Administration)  
**Runtime:** Adobe ColdFusion 2021 / MySQL 8 / `CareBridgeDSN`  
**Data classification:** Synthetic demonstration data only

## Included files

- `legacy/wwwroot/components/AppointmentService.cfc`
- `legacy/wwwroot/components/NavigationService.cfc` (updated to enable Appointments & queues for users with relevant permissions)
- `legacy/wwwroot/appointments.cfm` — facility appointment register and date/search filters.
- `legacy/wwwroot/appointment-book.cfm` — appointment booking.
- `legacy/wwwroot/appointment.cfm` — appointment details, check-in and cancellation.
- `legacy/wwwroot/appointment-edit.cfm` — edit/reschedule booked appointments.
- `legacy/wwwroot/reception.cfm` — walk-in registration and queue worklist/state transitions.
- `legacy/wwwroot/queues.cfm` — facility queue configuration.

## Existing schema reused — no migration

This batch uses the existing `appointments`, `appointment_services`, `queues`, `queue_entries`, `patients`, `patient_names`, `departments`, `facilities`, and `audit_logs` tables from migration `001_initial_schema.sql`. It reuses the existing permission codes:

- `APPOINTMENTS.APPOINTMENTS.VIEW`
- `APPOINTMENTS.APPOINTMENTS.CREATE`
- `APPOINTMENTS.APPOINTMENTS.UPDATE`
- `APPOINTMENTS.QUEUES.VIEW`
- `APPOINTMENTS.QUEUES.MANAGE`

No database migration or new RBAC permission is included.

## Workflow implemented

1. Book an appointment for an active patient in the organisation, with optional active department from the selected facility.
2. Appointment number is generated after insert; a unique temporary number avoids collisions during the insert transaction.
3. Appointment can be updated/rescheduled while still `BOOKED`.
4. Appointment cancellation requires a reason and changes status to `CANCELLED`.
5. Reception checks in a booked appointment to a compatible active facility queue. Check-in and queue-entry creation run in one transaction. Repeated check-in returns the existing active queue entry rather than creating another.
6. Reception can register a walk-in patient directly into an active queue.
7. Queue progression is server-validated: `WAITING → CALLED → IN_SERVICE → COMPLETED`; a called patient can be returned to waiting. Cancellation is permitted from active states.
8. Queue numbers are generated per queue/day while serialising number allocation on the queue row.
9. Appointment and queue state changes write `audit_logs` events.

## Facility and security boundaries

- Every service operation validates active facility access against the user's active facility assignments or network administrator status.
- Every appointment and queue query is constrained by organisation and facility.
- Patient selection is constrained to the current organisation and active patients.
- Department and queue selections are validated against the active facility.
- Protected service methods enforce the existing permission codes, not only page-level visibility.
- POST actions require the existing session CSRF token.
- Appointments and queue entries are not physically deleted.

**Inherited limitation:** the existing `AuthorizationService` aggregates permissions across active roles and does not yet enforce department-level assignments. This batch enforces facility scope; department-level authorisation hardening remains a separate security task. This demo must not be used with real patient data.

## Installation

1. Extract the ZIP.
2. Copy the contents of `legacy/wwwroot/` into the existing project `legacy/wwwroot/`, preserving folders and overwriting `components/NavigationService.cfc`.
3. Copy this document into the project's `documentation/` directory.
4. Restart ColdFusion:

```powershell
docker restart carebridge-coldfusion
```

No SQL migration is required. Configure at least one active queue per facility through `queues.cfm` before testing check-in or walk-ins.

## Runtime test sequence

Use a Receptionist or Facility Administrator in a facility workspace, and use synthetic patients only.

1. Open `queues.cfm`; create a queue for an active department (or a facility-wide queue).
2. Open `appointment-book.cfm`; book a patient for a future/current test time and optionally select the same department.
3. Confirm the appointment appears in `appointments.cfm` for its date and search by patient number/appointment number.
4. Open the appointment, reschedule it, and verify the new time persists.
5. Check it in to a compatible queue; confirm redirect to `reception.cfm` and one queue entry appears.
6. Re-open/check in the same appointment again and verify no second active queue entry is created.
7. Register a walk-in and verify it appears with a queue number.
8. Progress an entry through call, in-service and complete. Verify invalid transitions are rejected.
9. Cancel a separate booked appointment with a reason and verify status and audit event.
10. Verify another facility's appointments and queues cannot be accessed by changing URL IDs or facility context.
11. Verify a user without the relevant permission is denied direct page/service access.
12. Inspect `audit_logs` for `APPOINTMENT_BOOKED`, `APPOINTMENT_UPDATED`, `APPOINTMENT_CANCELLED`, `APPOINTMENT_CHECKED_IN`, `WALK_IN_REGISTERED`, `QUEUE_CREATED`, and `QUEUE_*` events.

## Known boundaries / follow-up

- This patch has been statically reviewed against the v0.4.0 source and DDL but has not been executed on the user's running ColdFusion/MySQL instance. Runtime verification is required before committing.
- Appointment service/catalogue selection is deferred; `appointment_services` is not yet populated by this batch.
- No provider/clinician resource calendar, capacity rules, conflict detection, recurring bookings, SMS/email reminders, or external calendar integration is included.
- Queue entries are ready for future encounter linkage, but this batch deliberately does not create clinical encounters. Encounter creation belongs to the clinical management batch.
- The queue schema has no dedicated date counter table; queue numbers are allocated using the facility queue row as the serialisation lock and a same-day count.
- Queue configuration status changes are not included; inactive queues can be managed in a later administration enhancement.
