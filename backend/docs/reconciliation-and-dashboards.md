# Milk Reconciliation & Dashboards

## The balancing rule

Every litre a collector receives, from farmers or from another collector,
must leave as a **sale to a customer** (coolers included), a **transfer to
another collector**, or be logged as **spoilage**:

```
collected + received  =  sold + transferred out + spoiled + unaccounted
unaccounted = collected + received − sold − transferred out − spoiled
```

(collected: non-rejected; sold: non-voided; transfers: non-cancelled.)
Across a whole Sacco, transfers cancel out: each litre transferred out is
received by someone. See [milk-transfers.md](milk-transfers.md).

| Unaccounted | Status | Meaning |
| :--- | :--- | :--- |
| within tolerance | `BALANCED` | All milk is accounted for |
| above tolerance | `MISSING` | Milk collected but never sold or logged: loss, theft, or an unrecorded delivery |
| below −tolerance | `OVERSOLD` | More sold than collected: a recording mistake, a missing collection entry, or added water |

Before this change, "net delivered to cooler" was *assumed* to be whatever was not
sold or spoiled, so every day balanced by definition and losses were invisible.

The rule lives in one place, `pkg/reconcile` (`Balance` with `Flows` for a
collector; `Compute` for Sacco totals, where transfers cancel out), and is used
by collector reconciliation, both reports and both dashboards.

### Tolerance

Scales and dip-sticks are never exact. Each Sacco sets
`reconciliation_tolerance_litres` (default `0`) in `PUT /api/v1/sacco/settings`:
the litres of difference allowed **per collector per day**. Period and Sacco-wide
views allow `tolerance × collector-days`.

A Sacco-wide total can balance while individual collectors do not (one collector's
missing milk cancels another's oversold milk). The Sacco ledger therefore lists
the **collectors to check** separately.

## Where it appears

| Endpoint | Scope |
| :--- | :--- |
| `GET /sacco/reconciliation?date=` | One collector's day. Collectors see only their own. |
| `GET /sacco/reports/reconciliation?from_date&to_date` | Sacco ledger: volumes, sales by customer type, unaccounted litres, money (owed to farmers, revenue, paid at sale, credit, gross margin, customers owe now), per-collector summaries, and for a period longer than a day `days`: each day with milk (collected, sold, spoilt, sales KES, balance status; tolerance per collector who took milk that day) |
| `GET /sacco/reports/collector-audit` | Per-collector balance over a period, with `tolerance_litres` (per collector per day) so the app balances each day of the period the same way |
| `GET /sacco/dashboard/summary?days=` | Executive cards (today's balance status, month gross margin, receivables) and daily trend including unaccounted litres |
| `GET /sacco/dashboard/collector` | A collector's day, including unaccounted litres, cash received, and litres received from / transferred to other collectors |
| `GET /sacco/dashboard/recording?date=` | Who has recorded on a day (today by default): each collector's intakes, litres, farmers, sales, last save and last day they recorded; farmers today and in the last 30 days. `dashboard.executive.read` |

Per-collector views (`/sacco/reconciliation`, the collector audit, the ledger's
collector summaries and the collector dashboard) include
`total_received_litres` and `total_transferred_out_litres`; the day view also
lists the day's `transfers`. The ledger has `total_transferred_litres` and the
executive cards `today_transferred_litres`, for information: they do not change
the Sacco's balance.

There is no "to station" or "net handover" figure: deliveries to coolers and
stations are sales to a customer like any other.

**Breaking change:** `net_delivered_litres`, `net_coolant_*` and `discrepancy_litres`
were removed. Use `unaccounted_litres`, `balance_status`, `is_balanced` and
`allowance_litres` instead.

In the app, **Reports** chooses its period: **Day**, **Week** (Monday to
Sunday), **Month** (the default) or **Dates** from a calendar; the arrows step
by that period and stop at today. All three tabs and their detail screens use
the same dates (`reportPeriodProvider`). On a week, month or chosen dates, the
Ledger ends with **Day by Day**; tapping a day shows that day alone.

## Who has recorded today

Milk that is not recorded cannot be balanced or paid, so the admin's and the
board's Home starts with **Recording today**: "3 of 4", each collector with
what they have saved and when, and those with nothing in red with the last
day they recorded (`internal/dashboard/recording.go`).

The collectors expected are active staff who may record intake
(`milk.collections.create`) and either are not admins (no
`milk.collections.manage`) or recorded intake or a sale in the last 30 days;
anyone else who recorded that day is added.

**The daily SMS.** A Sacco can have up to 5 numbers (the chairman, the
manager) in `sacco_settings.recording_sms_phones`, and an hour
(`recording_sms_hour`, default 11, Nairobi time). App: Settings → **Daily
recording SMS**; `PUT /api/v1/sacco/settings {"recording_sms_phones": "0712…, 0722…", "recording_sms_hour": 11}`
(empty phones turns it off). The `recording-sms` job runs every 30 minutes
and, once the hour has passed, sends each ACTIVE Sacco with numbers one SMS a
day, for example:

> Maru Dairy, Mon 14 Dec, 11:02: 3 of 4 collectors have recorded: 210 L from 38 farmers. Nothing yet from: Alice.

`recording_sms_sent_on` is claimed with a conditional update before
sending, so a restart or a second run never sends twice.

## Performance

The dashboards and reports used to run one query **per day** and **per
collector** (about 90 queries for a 30-day trend, and 3 per user for the
collector audit). They now use:

- **One grouped query per table** (`GROUP BY collection_date`, or `GROUP BY collector_id`),
  merged in Go with zero-filled days. The ledger's day by day is 3 more grouped
  queries (intake, sales, spoilage by date), run only for periods longer than a day. The executive dashboard runs 7 queries
  for any range, and the collector audit runs 3 however many collectors there are.
- **Plain date comparisons** (`collection_date BETWEEN ? AND ?`) instead of
  `DATE(collection_date)`. The columns are already `DATE`, and wrapping them in a
  function stops the database using the `(sacco_id, date)` and
  `(sacco_id, collector_id, date)` indexes.

At Sacco scale (thousands of records a day) this answers in milliseconds.
Summary tables or caching are not needed unless measurements show otherwise.
Webhooks would not help here: they push events to other systems and do not make
reads faster.
