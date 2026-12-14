# Platform Console

A web console for the people who run DairyGo (platform operators), served by the
API itself at **`/platform`** (e.g. `https://apis.dairy.urizon.co.ke/platform`).
It is plain HTML/CSS/JS embedded in the Go binary (`web/platform`), so there is
nothing extra to build or host.

## Who can sign in

Only **platform super users**: `is_super_user = true` and no `sacco_id`. Sacco
staff who try are told to use the mobile app, and every console endpoint also
requires the `platform.manage` permission, which no Sacco role has. To check who
has access:

```sql
SELECT id, username FROM users WHERE is_super_user = true AND sacco_id IS NULL;
```

## What it does

| Page | Actions |
| :--- | :--- |
| **Overview** | Saccos by status, active farmers, staff, milk today/this month, sales, owed to farmers, what customers owe, failed requests and server errors in the last 24h; one row per Sacco |
| **Saccos** | Search, onboard a Sacco with its first admin |
| **Sacco → Staff** | Add staff (roles 1/2/3/4: admin, collector, board, accountant), change role, deactivate/reactivate, unlock after failed logins, reset password, remove (see [staff-management.md](staff-management.md)) |
| **Roles & permissions** | What each Sacco role may do, as tick boxes; applies at once in every Sacco and is audited (see [authorization.md](authorization.md)) |
| **Sacco → Farmers** | Search farmers, register a farmer on the Sacco's behalf (same rules as the Sacco admin) |
| **Sacco → Late entries** | Enter a forgotten milk intake, sale, spoilage or transfer for an earlier day, with a reason, for the collector it belongs to; list of everything entered late (Sacco admins can do this themselves up to 31 days back; the console has no limit; see [collections-and-pricing.md](collections-and-pricing.md)) |
| **Sacco → Farmers → Merge farmers…** | One farmer registered twice (e.g. recorded as "Janet Kamunya", really "Janet Murage"): choose the wrong and the right farmer and a reason, check what moves, then merge (see below) |
| **Sacco → Who recorded** | Records saved on the wrong collector's account (e.g. on a colleague's phone that was still signed in): choose the account and day, tick the records and move them to the collector who made them, with a reason (see below) |
| **Sacco → Activity / Errors** | That Sacco's audit trail and failed requests |
| **Sacco actions** | Edit details, suspend, deactivate, reactivate (with a reason, kept in the audit trail) |
| **Audit trail** | Every create, edit, status change and void across all Saccos, with before/after values |
| **Errors** | Every API request that failed (status ≥ 400), with user, Sacco, message and timing |
| **SMS logs** | Messages sent by all Saccos, with delivery status |

API: `/api/v1/admin/overview`, `/admin/saccos/{id}/users`, `/admin/saccos/{id}/members`,
`/admin/users/{id}/status|unlock|reset-password|role`, `DELETE /admin/users/{id}`, `/admin/audit-logs`,
`/admin/error-logs`, `/admin/sms-logs`, `/admin/saccos/{id}/late-entries`, `/admin/saccos/{id}/collector-records` (and `/move`),
plus the existing `/admin/saccos` endpoints.
See `/docs` under **Platform Console**.

## Moving records to the collector who made them

When a collector's phone fails and they work on a colleague's phone that is
still signed in, their intakes, sales, spoilage and customer payments are
saved as the colleague's. **Sacco → Who recorded** lists what one account
saved on a day (intakes, sales and spoilage for that day, customer payments
dated that day), in the order saved, so the ones made in that window can be
ticked and moved (`internal/collection/reassign.go`).

- Only who made the record changes (`collector_id`, or `recorded_by_id` on a
  payment). Litres, prices, the day and the farmer's pay stay, so a paid
  month can be corrected too.
- Both collectors' daily balances, the collector audit and "who recorded"
  on customer statements follow at once: they are worked out from the records.
- A reason is required and kept in each record's history (Activity: "Recorded
  by Alice Wanjiru → Bob Kamau").
- Every chosen record must still be on that account, or nothing moves (so two
  people correcting at once cannot half-move a day).
- Transfers are not moved (one belongs to two collectors): void and enter again.
- Sacco admins do the same in the app (Entered late → **Move records**;
  permission `milk.records.move`, held by role 1 from migration `00034`) for
  records up to 31 days old: `GET /api/v1/sacco/collector-records?collector_id&date`
  and `POST /api/v1/sacco/collector-records/move`. Older records, and moves
  without the permission, are for DairyGo support in the console.

## Merging a farmer registered twice

A collector may record a farmer under a wrong name and later register her
again under the right one, so her milk is split across two farmers.
**Sacco → Farmers → Merge farmers…** (`POST /admin/saccos/{id}/farmers/merge`,
`payout/merge.go`) first shows what would move (`preview: true`), then:

- moves milk not yet paid (dated after `payroll_closed_through`) to the right
  farmer, keeping its date, litres and price;
- moves advances, charges and adjustments no pay run has taken yet;
- moves any balance left from paid months (a debt carried forward, or pay
  still due) as a pair of adjustments, "Balance moved to …" and "Balance
  from …";
- makes the wrong farmer inactive. Nothing is removed: months already paid
  stay under the name they were paid under, with their shares and payslips.

All of it happens in one transaction, and each moved record's history
carries the reason. Sacco staff can't merge (403). The right farmer must be
active. When a balance was moved, the wrong farmer appears once more on the
next pay run at net 0 (brought forward and the adjustment cancel out). They
are on no payment list and are clear after that. A draft pay run must be
worked out again, though approval does that anyway. The wrong farmer's own
buying price and deduction settings are not moved; the preview says when
they had a price.

## Importing opening shares

The shares each farmer held before DairyGo, from the Sacco's spreadsheet.
**Sacco → Farmers → Import opening shares…** (`POST
/admin/saccos/{id}/shares/import`, `payout/shares_import.go`) takes an Excel
(.xlsx) or CSV file with a membership number column ("Member No",
"Membership number", "No.") and a shares column ("Shares", "Amount",
"Balance"), and the day they were held (usually the day before the books
start). It checks the file first and says how many farmers and how much,
which numbers are unknown and who already has opening shares; nothing is
imported while the file has a problem (an unreadable amount, a number twice).
Farmers who already have opening shares are left alone, so the file can be
run again after fixing unknown numbers. With more than one savings
deduction, name the one they count towards. Platform operators only.

## Account enforcement

- **Suspending or deactivating a Sacco** signs out all of its staff at once. Every
  request checks the Sacco's status, and login and token refresh refuse them
  with "your Sacco account is suspended". Their data is untouched.
- **Deactivating a user** takes effect at once for the same reason; their refresh
  tokens are revoked.
- **Resetting a password** also clears any lockout and ends existing sessions.
- Platform accounts cannot be changed from the console.

## Error log

`middleware.RecordFailures` stores every `/api/...` request that ends with status
400 or above in `system_logs`: method, path, query, status, the error message
returned, request ID, user and Sacco (from the token), duration, IP and client.
**Request bodies are never stored**, so passwords cannot leak into logs. Saving
happens in the background and never slows the response. Entries older than 30
days are deleted daily.

- `ERROR` (5xx) means something broke on the server and needs attention.
- `WARN` (4xx) shows what users struggled with: validation errors, locked
  records, failed logins.

## Security notes

- The console is served with a strict Content-Security-Policy (own scripts,
  styles and API only; no inline code; no framing).
- All data is rendered with `textContent`, never `innerHTML`, so names typed by
  users cannot inject markup.
- The session token lives in `sessionStorage` and ends when the tab closes.
