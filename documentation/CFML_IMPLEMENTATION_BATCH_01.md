# CareBridge HIS — CFML Implementation Batch 01

## Scope
This batch replaces the runtime verification landing page with the authenticated application shell and database-backed dashboards.

### Added
- `legacy/wwwroot/components/DashboardService.cfc`
- `legacy/wwwroot/components/NavigationService.cfc`
- `legacy/wwwroot/assets/css/carebridge.css`
- `legacy/wwwroot/assets/js/carebridge.js`

### Replaced
- `legacy/wwwroot/index.cfm`

## Dashboard behaviour
- Network workspace metrics are scoped to the active organisation.
- Facility workspace metrics are scoped to the selected facility.
- Network facility activity displays appointment, open encounter and queue counts per active facility.
- Facility dashboard displays department appointment and open encounter counts.
- Metrics are queried from the MySQL database; no fabricated KPI values are inserted.
- Patient counts at facility level are distinct patients with encounters at that facility because the patient master table is network-scoped and does not have a facility ownership column.

## Navigation
Only Dashboard is enabled in this batch. Other modules are shown as planned/disabled navigation items and will be enabled as their functional implementation batches are delivered. This avoids links to unfinished pages.

## Installation
Copy the contents of `legacy/wwwroot` into the existing `legacy/wwwroot` directory, preserving existing authentication components and pages. The archive contains the full project source as well as the individual batch patch.

No database migration is required for this batch.

## Verification checklist
1. Sign in using the existing development administrator account.
2. Select Network workspace and confirm the network dashboard renders.
3. Confirm active facility count, active users and registered patients match database counts for the organisation.
4. Confirm facility activity table shows the active CareBridge facilities.
5. Switch workspace and select each facility; confirm the facility dashboard renders.
6. Confirm facility metrics and department activity are scoped to the selected facility.
7. Confirm mobile sidebar opens and closes.
8. Confirm sign-out still works.

## Known constraints
- Operational modules are not yet implemented; navigation items remain disabled intentionally.
- The dashboard uses database records available at request time and does not cache metrics.
- The demo remains synthetic-data-only and is not clinically validated or production-ready.
