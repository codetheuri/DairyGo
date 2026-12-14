# Milk Collections, Pricing & Audit History

How farmer milk intake is recorded, priced, corrected and audited. The rules live
in `internal/collection` (`service.go`, `rules.go`); the audit store is `pkg/audit`.

---

## Recording a collection

`POST /api/v1/sacco/milk-collections` is accepted only when:

- the farmer (`member_id`) exists **in the caller's Sacco** (otherwise `404`);
- the farmer is `ACTIVE` (suspended or inactive farmers get `400`);
- there is no other collection for the same farmer, date and shift;
- a buying price is in force on the collection date (see below).

The farmer receives an SMS receipt when an SMS provider is configured.

## Today; earlier days by Sacco admins (31 days) or the console

Collectors record intake, sales, spoilage and transfers **for today only**,
and only their own. An earlier day is refused with `403` ("ask your Sacco
administrator"), and a future date with `400`, for everyone.

**Sacco admins** (permission `milk.records.late`, held by role 1 from
migration `00034`) enter a missed record from the paper book **up to 31 days
back** (`LateDaysBack` in `internal/collection/late.go`) through the
ordinary endpoints, with:

- the day (`collection_date`, `sale_date`, `spoilage_date`, or the transfer's
  day);
- the collector the milk belongs to (`collector_id`; `from_collector_id` for
  transfers), so that collector's daily balance is right. `GET
  /api/v1/sacco/collectors` lists who can be chosen and the earliest day
  allowed;
- `late_reason` (at least 3 characters).

A record for **today** on another collector's account needs a reason too.
Older than 31 days is refused with `403` ("ask DairyGo support"): DairyGo
support enters it in the platform console (Sacco → Late entries,
`POST /api/v1/admin/saccos/{id}/late-entries/collections|sales|spoilage|transfers|payments`),
with no limit. Unrecorded customer payments can also be entered for a date
there (migration `00027`).

The record is marked with `late_reason` and `entered_by_id` (migrations
`00025` and `00027`); lists return `entered_by_name`, and the app shows
"Entered late by *name*: *reason*" ("DairyGo support" for the console). The
Sacco's rules still apply: a paid period stays closed (`409`), one record per
farmer, day and shift, intake is priced for its day, and the farmer gets the
SMS receipt. The rule is `recordDay` in `internal/collection/late.go`
(table-tested).

**Entered late** (app: More, or Home → Recording today → Entered late; `GET
/api/v1/sacco/late-entries?from&to`, `milk.records.read_all`) lists the
records entered after their day or for another collector, by month, with how
many each collector's account had entered for them. Many for one collector
means they are not recording as the milk comes in.

Records saved on the wrong collector's account are **moved**, not entered
again: see [platform-console.md](platform-console.md#moving-records-to-the-collector-who-made-them).

## Buying prices are a schedule

Each `POST /api/v1/sacco/milk-prices` adds a row with an `effective_date`. Nothing is
overwritten, so the rows form a rate schedule:

| Effective date | Price / L |
| :--- | :--- |
| 1 Sep | 40 |
| 26 Sep | 50 |
| 7 Oct (future) | 60 |

A collection is priced at **the latest price whose effective date is on or before
the collection date**, and that price is snapshotted on the record. In the example,
a collection dated 20 Sep costs 40/L, one dated today costs 50/L, and the 60/L
price starts applying automatically on 7 Oct. `GET /milk-prices/active` returns the
price in force today.

`is_active = false` marks a price row as voided; voided rows are never used.

### A price from an earlier date

A price applies to milk from its date, including milk already recorded and not
yet paid. Each record stores its price, and a pay run adds up the stored totals
(`milk_collections.total_amount`), so saving a schedule row alone would change
nothing. `POST /milk-prices` therefore also reprices (`SetPrice` in
`internal/collection/sacco_price.go`, using `pricedOn`, the one rule):

- every record dated from the price's date and after `payroll_closed_through`
  that the rule prices differently gets the new price and total, in one
  transaction, each with a history line ("Sacco price from 1 Oct 2026: KES
  45.00 (reason)");
- months a pay run has closed never change; when the date falls in one, the
  reply has `paid_through` and only later milk moves;
- farmers on their own price stay on it (`own_price_farmers` counts them);
- rejected milk is repriced too but left out of `value_change`, since it is
  not paid.

`preview: true` only says what would change (`repriced`, `farmers`, `litres`,
`value_change`); the app shows that before saving. An earlier date that changes
recorded milk needs a `reason` (400 without one, so an older app cannot reprice
unseen). Entering the price already in force for a date adds no second row and
only reprices, which is how milk recorded before this rule existed is brought
to a price already on the schedule. A wrong price is corrected the same way:
enter the right one for the same date. A draft pay run must then be worked out
again; if it is not, approval refuses because the total no longer matches.

Records save in batches (`repriceBatch`, `audit.RecordAll`): 20,000 records take
about 8 seconds locally, and the preview under half a second.

## A farmer's own price

Some farmers are agreed a different price (e.g. 45 instead of the Sacco's
42). `member_prices` (migration `00026`) is a farmer's own schedule: the
latest row on or before a day sets that day's price, and a row with no
price puts them back on the Sacco's price from its date. With no row, the
Sacco's schedule applies. `pricedOn` in `internal/collection/member_price.go`
is the one rule, used both at intake and when repricing (table-tested).

Adding or cancelling a row **reprices the farmer's unpaid milk**: every
collection dated after `payroll_closed_through` is compared with the rule,
and those whose price changes get the new price and total, each with a
history line ("Farmer price from 3 Oct 2026: KES 45.00 (reason)"). Paid
months never change. A draft pay run must be worked out again.

| Method | Path | Who |
| :--- | :--- | :--- |
| GET | `/sacco/members/{id}/prices` | `milk.prices.read`: price today, own or Sacco's, and the schedule |
| GET | `/sacco/members/{id}/price?date=` | `milk.prices.read`: the price for a day (intake form) |
| POST | `/sacco/members/{id}/prices` | `milk.prices.manage`: `price_per_litre` or `back_to_sacco_price`, `effective_date`, `reason`; `preview` only counts |
| POST | `/sacco/members/{id}/prices/{price_id}/void` | `milk.prices.manage`: cancel a row (with `reason`) |

App: Farmer profile → **Buying price** (Set own price, with the number of
records that will change shown before saving); Record Intake shows the
farmer's own price once they are picked.

## Who can edit, and when

| Caller | May edit |
| :--- | :--- |
| Collector | Only their **own** records, only while `SUBMITTED`, only on the **day the record was created** |
| Sacco admin (`milk.collections.manage`) | Any `SUBMITTED` or `ADJUSTED` record; must give a `reason` |
| Anyone | Never a `VERIFIED` or `REJECTED` record (`409`); an admin must reopen it first |

An admin edit to a `SUBMITTED` record marks it `ADJUSTED`, so the collector can no
longer overwrite the correction. Quantity changes recalculate the total at the
record's **original** snapshot price. A shift change is refused if the farmer
already has a record for that shift and date.

Errors: `403` = not your record, `409` = the record's state does not allow the change.

## Status flow

```
SUBMITTED ──► VERIFIED ──► ADJUSTED (reopen) ──► VERIFIED
    │    └──► REJECTED ──► ADJUSTED (reopen) ──► REJECTED
    └──────► ADJUSTED
```

`PATCH /milk-collections/{id}/status` needs `milk.collections.manage`. Moving to
`REJECTED` or `ADJUSTED` requires a `reason`. Rejected collections are excluded from
payouts, reconciliation and dashboards.

## Audit history

Every create, edit and status change writes an `audit_logs` row **in the same
transaction** as the change: who did it, when, why, and JSON snapshots of the
values before and after.

`GET /api/v1/sacco/milk-collections/{id}/history` returns the trail, oldest first.

`pkg/audit` is generic (`entity_type` + `entity_id`), so other modules record their
history the same way:

```go
entry := audit.Entry{SaccoID: c.SaccoID, EntityType: "milk_collection", EntityID: c.ID,
    Action: audit.ActionUpdate, ActorID: userID, Reason: reason, OldValues: before, NewValues: after}
return r.db.Transaction(func(tx *gorm.DB) error {
    if err := tx.Save(c).Error; err != nil {
        return err
    }
    return audit.Record(tx, entry)
})
```
