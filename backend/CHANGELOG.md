# Changelog

All notable changes to the **Tusk** framework will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Added
- **Sacco admins enter missed days themselves, up to 31 days back** (migration `00034`, [docs/collections-and-pricing.md](docs/collections-and-pricing.md)): permission `milk.records.late` (admins by default). On Record Intake, Sale and Spoilage, and on transfers, **Earlier day** asks for the day, the collector the milk belongs to and why; the record is marked "Entered late by *name*: *reason*", priced for its day, and the farmer gets the SMS. Collectors still record only today, their own; older than 31 days still goes to DairyGo support. Record Intake has **Save and record next** for typing a paper book in quickly.
- **Entered late** (app: More, and from Home): each month's records entered after their day or for another collector, how many per collector, who entered them and why (`GET /sacco/late-entries`). Lists now return `entered_by_name`.
- **Sacco admins move records to the collector who made them** (`milk.records.move`, admins by default; Entered late → Move records), up to 31 days back; the console keeps no limit ([docs/platform-console.md](docs/platform-console.md)).
- **Who has recorded today** ([docs/reconciliation-and-dashboards.md](docs/reconciliation-and-dashboards.md)): first on the admin's and the board's Home, each collector with what they have saved, and in red those with nothing yet and the last day they recorded (`GET /sacco/dashboard/recording`).
- **Daily recording SMS** to up to 5 numbers (the chairman, the manager) at an hour the Sacco chooses (Settings → Daily recording SMS): how many collectors have recorded, litres and farmers, and who has not. Job `recording-sms` ([docs/background-jobs.md](docs/background-jobs.md)), never twice a day.
- **The books, phase 5: months, years and the bank** (migration `00033`, [docs/books.md](docs/books.md), [docs/finance.md](docs/finance.md)):
  - **close the books month by month** (Books → Months and years): brought up to date and checked first; nothing is dated in a closed month afterwards, so its statements never change. Staff keep recording: a record dated in a closed month that changes later posts its correction on the first open day. **Reopen** with a reason, kept in the history.
  - **year end**: one journal on the year's last day moves its income and expenses to retained surplus and closes its months; the year's income statement still shows the year. Reopening reverses it.
  - **bank reconciliation** (Cashbook → Reconcile): import a bank or M-Pesa statement (CSV or Excel), lines matched to the cashbook automatically where certain and by hand otherwise; what is in the bank but not in DairyGo, and the other way round, with both balances. Matched cashbook lines are ticked.
  - the app can now pick a file (`file_selector`) to import statements.
- **The books, phase 4: the money flows the books could not see** (migration `00032`, [docs/books.md](docs/books.md), [docs/finance.md](docs/finance.md), [docs/payouts.md](docs/payouts.md)):
  - **other income** (interest, rent, items sold, grants) by income category, into one of the Sacco's accounts; on the income and expenditure and in the cashbook. App: Expenses & Money → Other income.
  - **suppliers and bills**: a bill counts as spending on its date and is paid later, in parts; what is owed shows per supplier and on the income and expenditure. App: Suppliers & bills.
  - **where a deduction's money goes**: the Sacco's income, the farmer's savings, or **paid over to a supplier** (an insurer, a union). Money taken for a supplier is owed to them (not income) until paid over; each deduction remembers where it went when taken.
  - **shares**: opening shares (typed in the app, or imported from a spreadsheet in the console), refunds to members who leave, transfers between members; opening shares count towards the shares target. Permission `payouts.shares.manage` (admin, accountant).
  - **opening balances** for what no record holds (fixed assets, loans), in the books' opening journal (Books → Opening balances).
  - in the books: Share capital (3000) for every savings deduction, Suppliers (2100) and Owed to *supplier* (2201…) kept from records and checked; Loans moved to 2500; income categories at 4301….
- **The books, phase 3: statements and files for other software** ([docs/books.md](docs/books.md)):
  - **income statement** for any period beside the one before (`/sacco/books/income-statement`), and **balance sheet** on any day beside the end of the last financial year (`/sacco/books/balance-sheet`); in the app (Books → Income statement / Balance sheet, a month or a financial year).
  - new downloads: Income Statement, Balance Sheet, Trial Balance, General Ledger, Journals and Chart of Accounts. The trial balance, ledger, journals and chart also come as **CSV** to import into the Sacco's own accounting software (`format=csv`; each report lists its `formats`).
- **The books, phase 2: a double-entry ledger** (`internal/ledger`, migration `00031`, [docs/books.md](docs/books.md)):
  - every sale, customer payment, expense, transfer, advance, charge, adjustment, pay run and payment of farmers' pay posts a balanced journal by itself, in the same transaction (through an audit hook, so console tools and batches are covered too); a changed or voided record gets a reversal and a new journal, never an edit.
  - the accountant starts the books from a day; everything before it becomes one opening journal (income and expenses before then go to retained surplus).
  - a chart of accounts made for each Sacco (an account per cash account, expense category and deduction), editable; **where records post** is data the accountant changes, from now on.
  - manual journals (balanced, not on accounts kept from records) and reversing them; trial balance on any day; each account's ledger; journal list with search.
  - **the check**: customers, farmers' accounts, pay due and every cash account must equal their records; shown on Books and the accountant's Home. **Bring up to date** and the nightly **check-books** job post anything missing.
  - app: a **Books** tab for the accountant (Customers moves to More and the Home); Books on More for admins.
- **The accountant, phase 1 of the books** (migration `00030`, [docs/finance.md](docs/finance.md)):
  - role 4 **Accountant**: money, farmer pay (prepares and pays, does not approve), customer payments and reports; no milk recording. Added from the app's staff screen or the console.
  - the app gives them their own layout: Home (money today and this month), Money, Farmer pay, Customers, More; chosen from permissions (`books.manage` without milk recording).
  - **every payment names its account**: customer payments, money paid at a sale, advances and farmers' pay go to the account chosen or, when none is, the Sacco's account for that way of paying, so cashbooks match the till and bank. The app shows the account on each form. Payments with no account are counted on the income and expenditure.
  - **financial year**: the month it starts is a setting (`/sacco/financial-year`), changeable at any time; Expenses & Money shows a month or a financial year, and report downloads offer this and last financial year.
  - the user profile now carries `role_id`.
- **A Sacco price from an earlier date now reaches milk already recorded** ([docs/collections-and-pricing.md](docs/collections-and-pricing.md)): unpaid milk from that date is repriced with a history line; paid months and farmers on their own price stay. The app's price dialog checks first and shows how many records and how much money change, and asks why. Before, the new price only applied to new intakes, so a pay run still used the old price. Entering a price already on the schedule reprices without adding a second row.
- **Merge a farmer registered twice** (console, Sacco → Farmers → Merge farmers…; [docs/platform-console.md](docs/platform-console.md)): the wrong farmer's unpaid milk, open advances, charges and adjustments, and any balance from paid months move to the right farmer with a reason in each record's history; the wrong farmer is made inactive and paid months stay as paid. Check first (preview). DairyGo support only. The console farmer list shows Paid by from the payout method.
- **Advances and charges forgotten on the day** ([docs/payouts.md](docs/payouts.md)): the app's Advance, Charge and Adjust sheets have a date (default today). An earlier date is allowed back to the first day not yet paid, needs a reason (kept in the history), and shows on the payslip; a month already paid is refused.
- **How each farmer is paid: M-Pesa or Bank** (migration `00029`, `pkg/payto`, [docs/payouts.md](docs/payouts.md)): set on the farmer (toggle in the app; Bank needs the account), filled in from existing details; the farmer list filters by Paid by. Each farmer is now on exactly one payment list (before, a farmer with a bank account and a phone was on both); The pay run register is now the **Pay sheet**, with a **Paid by** column.
- The **Farmer Payouts** report is now **Farmers' Milk Value** ("Milk value" instead of "Amount owed") and drops the Pay to column, with a "before deductions: not for paying farmers" line, so nobody pays from it. Pay-to details stay on the farmer, the Farmer Register and the payment lists.
- **A customer's price from a date** (migration `00028`, [docs/customers-and-ledger.md](docs/customers-and-ledger.md)): Sacco admins (`customers.prices.manage`) change the price from any day since the customer's first; their sales at the agreed price are repriced with a history line, typed prices and voided sales never change, and sales paid in full only when chosen. App: Customer → Price → Change price (check first).
- **Voided payments and sales stay on the statement**, crossed out with who voided them and why; a payment's line has a **Void payment** button for anyone who records payments. Payments are never edited.
- **Reports by day, week, month or chosen dates** (app): the period bar on Reports replaces the month stepper; the Ledger's new **Day by Day** list shows each day's milk and balance (`days` on `/sacco/reports/reconciliation`), and tapping a day opens it. [docs/reconciliation-and-dashboards.md](docs/reconciliation-and-dashboards.md)
- **Litres sold to each customer**: this month's litres on the customer list and the who-owes list (`month_litres`), and "Litres in period" on statements (`total_litres`). [docs/customers-and-ledger.md](docs/customers-and-ledger.md)
- **Move records to the collector who made them** (console, Sacco → Who recorded; [docs/platform-console.md](docs/platform-console.md)): for intakes, sales, spoilage and customer payments saved on a colleague's signed-in phone. Only who made them changes; needs a reason, kept in each record's history; DairyGo support only.
- **A farmer's own buying price** (migration `00026`, [docs/collections-and-pricing.md](docs/collections-and-pricing.md)): a price schedule per farmer (or back to the Sacco's price) from a date; their unpaid milk from that date is repriced with a history line, paid months never change. App: Farmer profile → Buying price; Record Intake shows the farmer's price.
- **Farmer pay** (`internal/payout`, migrations `00021`, `00022`, [docs/payouts.md](docs/payouts.md)):
  - every farmer has an account; advances (with a per-period limit), charges and adjustments;
  - deductions are rules each Sacco sets (fixed, percent, per litre or fee bands; every run, once, yearly or until a target), with per-farmer amounts, targets and exemptions;
  - monthly pay runs: draft, approve (which closes the period and locks its milk records), mark paid one by one or in bulk;
  - M-Pesa and bank payment lists, register and payslip PDFs.
- **Advance rules** (migration `00024`): besides the KES limit per period, a Sacco can give advances only from a day of the month (e.g. from the 15th), and cap them at a share of the milk a farmer has delivered since the last pay run, less what they owe (no milk, no advance). App: Settings → Advance rules.
- **The Sacco's money** (`internal/finance`, migration `00023`, [docs/finance.md](docs/finance.md)):
  - cash accounts with cashbooks fed by customer payments, cash sales, advances, farmers' pay, expenses and transfers;
  - expenses by category;
  - income and expenditure.
- **New reports:** deductions, farmer balances, income and expenditure, expenses and cashbooks.
- **Console:** a Sacco → Pay & money (read-only).
- **Downloadable reports, PDF and Excel** (`internal/export`, `pkg/document`, migration `00020`): nine reports (farmer payouts, farmer statement, collections, sales, customer statement, customers owing, milk balance by collector, Sacco summary, farmer register) made on the server with the Sacco's letterhead and logo. `GET /api/v1/sacco/exports` lists the ones the caller may download; `GET /api/v1/sacco/exports/{key}` returns the file. Collectors get only their own rows. Sacco logos: `PUT/GET/DELETE /api/v1/admin/saccos/{id}/logo`, `PUT/GET /api/v1/sacco/logo`. See [docs/report-downloads.md](docs/report-downloads.md).
- **App: save, delete and developer details.**
  - Save a downloaded report to the phone (Android's "Save as", no storage permission).
  - Delete one downloaded report, or all of them.
  - Developer details on the splash and sign-in screens and in More → About DairyGo.

### Changed
- **Rates on farmer pay:** each pay run line carries `rates` (milk split by the price it was recorded at), `rate` and `mixed_rates`. The payslip (PDF and app) shows one milk line per price; the register gains a **Rate** column (an average marked * when the period had more than one price). The register's B/f and C/f are now **Brought fwd** and **Carried fwd**, with a key.
- **Customer statements say who recorded each line:** every sale and payment carries `recorded_by`, `recorded_at`, `rate`, `method`, `reference` and `late_reason`; in the app, tap a statement line to see them. The Customer Statement report gains **Rate** and **Recorded by** columns.
- **Milk records are for today only** for Sacco staff (collectors and Sacco admins): intake, sales, spoilage and transfers dated another day are refused by the API (the app's transfer date picker is gone). **Late entries** for an earlier day are made in the platform console (Sacco → Late entries) with a reason, for the collector the milk belongs to; they are marked "Entered late" (migration `00025`) and still respect the paid-period lock.
- **Milk balance wording:** milk collected but not yet sold, moved or recorded as spoiled shows as **"150 L not sold yet"** instead of "missing" (it is usually still in the can or cooler); more sold than collected shows as **"sold over collected"**. App, report downloads. API status codes (`MISSING`, `OVERSOLD`) are unchanged.
- **Milk difference never shows negative:** collected 142.5 L and sold 312 L reads **"Oversold 169.5 L"**, not "Not sold yet −169.5 L". The label follows the sign on every screen; the Milk Balance and Sacco Summary reports have separate **Not sold yet L** and **Oversold L** columns.
- **Next of kin is optional** when registering or editing a farmer. If any detail is given, the name is needed and a phone must have at least 10 digits.
- **Payslip SMS removed** (the endpoint, the app button and `pay_runs.sms_sent_at`) until the Sacco has SMS for it.

### Fixed
- **One password rule everywhere: at least 4 characters** (`auth.MinPasswordLength`). The platform console (add staff, reset a password, a new Sacco's administrator) asked for 8 while the app and the API asked for 4. Tests keep the API's password fields and the console's `PASSWORD_MIN` equal to it; the app uses `lib/core/constants/password_rules.dart`.
- **Routes needing no particular permission now require a signed-in user** (`guard.Protected(op, "")`): without a token they answer 401 (so the app renews an expired session) instead of reaching the handler, which answered 400 or 403.
- The collector audit report shows collectors' names instead of their usernames.
- **Background jobs are visible in the console** (migration `00019`, `internal/jobs`): **Background jobs** lists each job (mark idle farmers inactive, clear old logs, clear saved retries and ended sessions) with its schedule, last run and result, next run and history, and can **Run now**. Every run is recorded in `job_runs` (kept 90 days); a panicking job is recorded as failed instead of crashing the API, and runs cut off by a restart are marked interrupted. See [docs/background-jobs.md](docs/background-jobs.md).
- **Farmer status rules** (migration `00018`):
  - suspended farmers cannot supply milk (`409`);
  - inactive farmers can, and become active when they do;
  - active farmers with no milk for the Sacco's period become inactive automatically (daily). The period is `sacco_settings.inactive_after_days`: 60 by default, 0 = never, and changeable in the app, the console (`PUT /api/v1/admin/saccos/{id}/settings`) or the API.
  - Status changes (`PATCH /sacco/members/{id}/status`, now with `reason`, required to suspend) are recorded in the farmer's history, and the console can change a farmer's status.
  - `GET /sacco/members?can_supply=true` lists farmers whose milk may be taken.

  See [docs/farmer-status.md](docs/farmer-status.md).

### Changed
- **Farmer lists show active farmers first**, then inactive, then suspended (newest first within each), unless another `sort` is asked for. This applies to the app's directory and picker and the console.
- Collection errors no longer start with `locked: `, `forbidden: ` or `not found: `; the message is a plain sentence for the user.
- The console shows a rule the server refused as a plain sentence ("Give a reason for suspending the farmer").
- **Import a Sacco's farmer register** (`dairy-cli members import`): loads farmers from CSV, checking the whole file first; `--replace` (with `--confirm <code>`) first clears that Sacco's test farmers, milk records, customers and their history, keeping staff, settings and prices; `--dry-run` reports without changing anything; all in one transaction. See [docs/importing-farmers.md](docs/importing-farmers.md).

### Changed
- **Farmers registered without a membership number continue the Sacco's own numbering** (after `150` comes `151`, at least three digits) instead of `MEM-0001`, and a number is never given out twice, even after farmers are removed.

### Added
- **App updates with one tap** (mobile): on Wi-Fi a new version downloads by itself and the app offers **Restart**; the install uses Android's `PackageInstaller`, so on Android 12+ updates after the first install without Android's "Update?" question, and the app asks to reopen after updating. On mobile data the user still starts the download. See `mobile/docs/releases.md`.
- **Edit a farmer's details and see who changed them**: `PUT /sacco/members/{id}` validates names, phone and M-Pesa number, clears an optional field sent empty, and records every change (old and new values) in the audit trail; `GET /sacco/members/{id}/history` lists them. Payout details decide where money goes, so their changes are always traceable.
- `TestAllRoutesRegister` registers every module's routes in a test, so a start-up panic (e.g. two response types with the same schema name) is caught before deploy.

### Changed
- **Next of kin is optional** when registering or editing a farmer. If any detail is given, the name is needed and a phone must have at least 10 digits.
- **Payslip SMS removed** (the endpoint, the app button and `pay_runs.sms_sent_at`) until the Sacco has SMS for it.

### Fixed
- **The Docker image built each command from its `main.go` only**, so a command split over several files (the CLI's `members import`) failed to build. It now builds each command's package.
- **`ship.sh` reported "Shipped" when the server's build failed**: the old container kept running and passed the health check. It now stops with the build's error.
- **In-app updates were never offered** by apps 1.4.0 and 1.4.1: they compared Android's `versionCode` (build + 2000 on arm64) with the published build. `GET /api/v1/app/version` now answers apps that send no `scheme` in that scale; fixed apps send `scheme=2`.

### Added
- **Next of kin for farmers** (migration `00017`): name, relationship and phone are required when registering a farmer (`POST /sacco/members`, and the console). Farmers registered earlier have none until edited; editing any of the three must leave all three complete.
- **Role permissions are data**: the console has a **Roles & permissions** page; changes apply on the next request, in every Sacco, and are audited. Login, refresh and `/auth/me` return the user's `permissions` for the app. Platform-only permissions cannot be given to Sacco roles. `GET /auth/permissions` now returns `name`/`description` in lower case.
- **`milk.records.read_all`** replaces the check on the role's name for who sees every collector's records (granted to administrators and board members by migration `00017`).
- **Permissions sync at start-up** (with `AUTO_MIGRATE=true`): permissions added in code appear in the database without running `auth sync` by hand.
- **Migrations on start-up**: with `AUTO_MIGRATE=true` (set in `docker-compose.yml`) the API applies pending migrations before it serves, and refuses to start if one fails. A deploy is now `git pull` and `docker compose up -d --build dairy-api`. See [docs/deployment.md](docs/deployment.md).
- **Change a staff member's role and remove staff** (migration `00016`): `PUT /api/v1/auth/users/{user_id}/role` and `DELETE /api/v1/auth/users/{user_id}` for Sacco administrators (own Sacco only), and `PUT /api/v1/admin/users/{id}/role`, `DELETE /api/v1/admin/users/{id}` plus buttons in the platform console. You cannot change your own account, and a Sacco's only administrator cannot be demoted or removed. Removal is a soft delete: the person is signed out at once, their records keep their name, and their username, email and phone can be reused. Both are audited. See [docs/staff-management.md](docs/staff-management.md).
- The role used for "sees everyone's records" checks is read from the database on every request instead of the token, so a role change applies immediately.
- **Milk transfers between collectors** (`/api/v1/sacco/milk-transfers`, migration `00015`): a collector hands milk to another; it counts at once for both (`collected + received − sold − transferred out − spoiled = unaccounted`). Same-day correction or cancellation by the sender, any time by admins with a reason, full history. Reconciliation, collector audit, ledger and dashboards include the figures. See [docs/milk-transfers.md](docs/milk-transfers.md).
- **App releases (`internal/appupdate`)**: `GET /api/v1/app/version` for the in-app updater (with `min_build` to force an update), resumable APK downloads at `/app/download/{arm64,armv7}` served as Android packages, and a download page at `/app` to share instead of APK files. Releases are read from `APP_RELEASES_DIR` (`./releases` in Docker). See [docs/app-releases.md](docs/app-releases.md).
- Response writers in the logger, failure recorder and idempotency middleware implement `Unwrap()`, so `http.ResponseController` works through them.
- **`make env`** (`scripts/init-env.sh`): creates `.env` with a random `JWT_SECRET`, or replaces a missing or weak one; never changes a good secret or prints it. Safe on every deploy.
- The collector audit report returns `tolerance_litres` (per collector per day), so clients can balance each day of a period by the same rule.
- **Safe retries (`internal/idempotency`)**: writes with an `Idempotency-Key` header run once per user and key; retries get the stored response (`Idempotent-Replayed: true`), so a lost response on a slow connection or a double tap never records a sale, payment or collection twice. Migration `00014`. See [docs/sessions-and-idempotency.md](docs/sessions-and-idempotency.md).
- **Sessions that follow activity**: access tokens last `ACCESS_TOKEN_TTL` (default 1h) and are refreshed silently; each refresh extends the session by `SESSION_IDLE_TIMEOUT` (default 720h), so users are signed out only after 30 days without using the app. Login and refresh return `access_expires_at` and `session_expires_at`.
- **Refresh token rotation with a 2-minute grace period and reuse detection**: a lost refresh response no longer signs the user out; reuse of an old token after the grace period revokes every session of that user.
- **Daily cleanup** of idempotency keys (48h) and ended sessions (7 days).

### Security
- The API refuses to start with an empty `JWT_SECRET`, the public example value from `docker-compose.yml`, or (in production) a secret shorter than 32 characters. `docker-compose.yml` now requires `JWT_SECRET` to be set.
- **Compressed responses**: JSON and console assets are gzip-compressed (`chi` `Compress`, outside `RecordFailures`); API responses shrink by about 85%, which matters on the slow connections collectors use.
- **Collections carry farmer names**: list rows include `member_name` and `membership_number`, so the app no longer downloads the farmer directory to label them.
- **Search collections by farmer**: `search` on `/sacco/milk-collections` matches the farmer's name and membership number, not only notes.
- **Full-name farmer search**: `search` on `/sacco/members` also matches "first last", so "John Kamau" finds him.
- **Platform console** at `/platform` (`internal/superadmin`, `web/platform`): overview across all Saccos, onboarding, suspend/reactivate, Sacco staff management (add, deactivate, unlock, reset password), registering farmers for a Sacco, and cross-Sacco audit trail, error log and SMS logs. See [docs/platform-console.md](docs/platform-console.md).
- **Error log**: every failed API request (status ≥ 400) is stored in `system_logs` without request bodies, kept 30 days (migration `00013`).
- **Sacco onboarding and status changes are audited**, with an optional reason.
- **Code-First RBAC Engine (`pkg/authz`)**: Multi-tenant-ready Role-Based Access Control system with permission constants, global registry, and runtime GORM DB synchronization.
- **Huma v2 Integration**: Strongly-typed HTTP API framework built on Chi with automated OpenAPI 3.0 specification (`/openapi.json`) and interactive documentation UI (`/docs`).
- **Permission Sync CLI (`tusk auth sync`)**: CLI tool with `--prune` option to sync code-declared permissions directly to runtime database tables.
- **Unified Querying Engine (`pkg/query`)**: Standardized query struct for pagination, field sorting, keyword searching, and response metadata (`query.Meta`).
- **Standardized API Envelope (`pkg/response`)**: Uniform JSON envelope structure (`success`, `message`, `data`, `errors`) across all endpoints.
- **Technical Documentation Suite (`docs/`)**: Comprehensive technical guides covering Architecture, Routing, Authorization, Database Migrations, Querying, and API Responses.
- **Contribution Guidelines (`CONTRIBUTING.md`)**: Architectural conventions and contribution rules for extending Tusk.

### Changed
- **Router Tagging & Schema Refinement**: Standardized Huma API operation tags and route descriptions across authentication and authorization endpoints.
- **Updated CI Pipelines**: Refreshed `.github/workflows/go.yml` to support Go 1.24.x and updated action versions.

### Added
- **Collection audit history**: every create, edit and status change of a milk collection is stored in the new generic `audit_logs` table (`pkg/audit`) in the same transaction, with actor, reason and before/after values. `GET /api/v1/sacco/milk-collections/{id}/history` returns it. See [docs/collections-and-pricing.md](docs/collections-and-pricing.md).

- **Customers & customer ledger** (`internal/customer`): coolers, processors, hotels, shops and individuals are customers; collectors add them on the spot while selling. Admins record and void customer payments; admins and board members see statements (running balance) and who owes what. See [docs/customers-and-ledger.md](docs/customers-and-ledger.md). Migrations `00010` (tables, backfill of existing sales) and `00011` (permissions).
- **Sale corrections and voids**: `PUT /milk-sales/{id}` (same edit rules as collections), `POST /milk-sales/{id}/void` (admin, reason required), `GET /milk-sales/{id}/history`.

- **Real milk reconciliation** (`pkg/reconcile`): `unaccounted = collected − sold − spoiled`, flagged `BALANCED`, `MISSING` or `OVERSOLD` within a per-Sacco tolerance (`reconciliation_tolerance_litres`, migration `00012`). Reports and dashboards add sales by customer type, cash vs credit, gross margin and receivables. See [docs/reconciliation-and-dashboards.md](docs/reconciliation-and-dashboards.md).

### Changed
- **Breaking: reconciliation fields.** `net_delivered_litres`, `net_coolant_station_litres`, `today_net_coolant_station_litres`, `net_coolant_litres`, `today_net_station_delivery_litres` and `discrepancy_litres` are replaced by `unaccounted_litres`, `balance_status`, `is_balanced` and `allowance_litres`. Ledger fields `total_field_sales_*` are renamed to `total_sold_litres` and `total_sales_revenue_kes`.
- **Dashboards and reports no longer run N+1 queries.** The executive dashboard runs 7 queries for any trend length (it was about 90 for 30 days); the collector audit runs 3 regardless of collector count. Date filters no longer wrap indexed columns in `DATE()`.
- **Breaking: sales belong to a customer.** `POST /milk-sales` takes `customer_id`, optional `unit_price` (defaults to the customer's agreed price) and `amount_paid`; `buyer_name`, `buyer_phone` and `payment_status` are no longer accepted, and `payment_status` is derived (`PAID`, `PARTIAL`, `CREDIT`). Ship the matching mobile release together with this backend.
- **Voided sales are excluded** from reconciliation, dashboards and reports.
- **List search is case-insensitive** on every database (Postgres `LIKE` was case-sensitive, so farmer and customer search missed differently-cased names).
- **Prices follow their effective date.** A collection is priced at the latest price effective on or before its date, so backdated collections get the correct historical rate and future-dated prices start automatically. Setting a price no longer deactivates older ones (migration `00009` reactivates existing rows).
- **Collections require an ACTIVE farmer from the caller's Sacco.**
- **Collection edit rules.** Collectors edit only their own `SUBMITTED` records on the day they were recorded; admins edit `SUBMITTED`/`ADJUSTED` records with a reason, and their edits mark the record `ADJUSTED`. `VERIFIED`/`REJECTED` records are locked (`409`) until reopened as `ADJUSTED`. Status changes follow a defined flow and `REJECTED`/`ADJUSTED` need a reason; the status reason no longer overwrites the collection's notes.

### Security
- **Suspended Saccos and deactivated users are locked out immediately.** Previously their access tokens kept working until expiry and suspension did not block login at all. Every request now checks the user is active and their Sacco is `ACTIVE`, and login and token refresh refuse them.
- **Sacco admins no longer act as platform super users.** The admin created during Sacco onboarding was flagged `is_super_user`, letting any Sacco admin list, edit, suspend and create Saccos across the platform. Onboarded admins are now role `1` (Sacco Administrator), and the auth middleware ignores `is_super_user` on any account with a `sacco_id`.
- **Staff registration is locked to the caller's Sacco.** `POST /api/v1/auth/register` previously trusted `sacco_id` from the request body, allowing accounts to be created inside another Sacco. Non-platform callers now always register into their own Sacco, with role `1`, `2` or `3` only.
- **Collectors can only view their own reconciliation.**
- Migration `00008` converts existing Sacco-bound super users to role `1` and grants Sacco roles the permissions they previously reached only through the super-user bypass (verify collections, edit farmers, reconciliation, SMS, settings).

### Removed
- **Scaffolding Tool (`cmd/genmodule`)**: Removed obsolete CLI code generator in favor of explicit, clean module composition.
- **Deployment Workflow (`deploy.yml`)**: Removed unused VPS SSH deployment GitHub action.
