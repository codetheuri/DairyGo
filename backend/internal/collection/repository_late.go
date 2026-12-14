package collection

import (
	"context"
	"time"
)

// LateRecord is one record entered after its day, for the console's list.
type LateRecord struct {
	Kind          string    `json:"kind" doc:"INTAKE, SALE, SPOILAGE, TRANSFER or PAYMENT"`
	ID            string    `json:"id"`
	Day           time.Time `json:"day" doc:"The day the record is for"`
	Litres        float64   `json:"litres"`
	Amount        float64   `json:"amount,omitempty"`
	CollectorID   uint      `json:"collector_id"`
	CollectorName string    `json:"collector_name"`
	Party         string    `json:"party" doc:"The farmer, the customer, what spoiled, or the receiving collector"`
	Reason        string    `json:"late_reason"`
	EnteredByID   *uint     `json:"entered_by_id,omitempty"`
	EnteredBy     string    `json:"entered_by"`
	EnteredAt     time.Time `json:"entered_at"`
	OtherID       uint      `json:"-"`
}

// lateRecordsSQL lists a Sacco's late entries across milk records and
// payments whose day is in @from..@to (NULL for no bound), newest first.
const lateRecordsSQL = `
SELECT * FROM (
SELECT 'INTAKE' AS kind, c.id, c.collection_date AS day, c.quantity_litres AS litres, 0.0 AS amount, c.collector_id,
       COALESCE(m.membership_number || ' ' || m.first_name || ' ' || m.last_name, '') AS party,
       c.late_reason AS reason, c.entered_by_id, c.created_at AS entered_at, 0 AS other_id
  FROM milk_collections c LEFT JOIN members m ON m.id = c.member_id
 WHERE c.sacco_id = @sacco AND c.late_reason IS NOT NULL AND c.deleted_at IS NULL
UNION ALL
SELECT 'SALE', s.id, s.sale_date, s.quantity_litres, s.total_amount, s.collector_id, s.buyer_name,
       s.late_reason, s.entered_by_id, s.created_at, 0
  FROM milk_sales s
 WHERE s.sacco_id = @sacco AND s.late_reason IS NOT NULL AND s.deleted_at IS NULL
UNION ALL
SELECT 'SPOILAGE', sp.id, sp.spoilage_date, sp.quantity_litres, 0.0, sp.collector_id, sp.reason,
       sp.late_reason, sp.entered_by_id, sp.created_at, 0
  FROM milk_spoilage sp
 WHERE sp.sacco_id = @sacco AND sp.late_reason IS NOT NULL AND sp.deleted_at IS NULL
UNION ALL
SELECT 'TRANSFER', t.id, t.transfer_date, t.quantity_litres, 0.0, t.from_collector_id, '',
       t.late_reason, t.entered_by_id, t.created_at, t.to_collector_id
  FROM milk_transfers t
 WHERE t.sacco_id = @sacco AND t.late_reason IS NOT NULL AND t.deleted_at IS NULL
UNION ALL
SELECT 'PAYMENT', p.id, p.payment_date, 0.0, p.amount, COALESCE(p.recorded_by_id, 0),
       COALESCE(c.name, ''),
       p.late_reason, p.entered_by_id, p.created_at, 0
  FROM customer_payments p LEFT JOIN customers c ON c.id = p.customer_id
 WHERE p.sacco_id = @sacco AND p.late_reason IS NOT NULL AND p.voided_at IS NULL
) x
WHERE (CAST(@from AS DATE) IS NULL OR x.day >= CAST(@from AS DATE))
  AND (CAST(@to AS DATE) IS NULL OR x.day <= CAST(@to AS DATE))
ORDER BY entered_at DESC
LIMIT 500`

// LateRecords lists the Sacco's late entries with staff names filled in.
func (r *Repository) LateRecords(ctx context.Context, saccoID, from, to string) ([]LateRecord, error) {
	bound := func(d string) any {
		if d == "" {
			return nil
		}
		return d
	}
	var rows []LateRecord
	args := map[string]any{"sacco": saccoID, "from": bound(from), "to": bound(to)}
	if err := r.db.WithContext(ctx).Raw(lateRecordsSQL, args).Scan(&rows).Error; err != nil {
		return nil, err
	}
	ids := make([]uint, 0, 3*len(rows))
	for _, x := range rows {
		ids = append(ids, x.CollectorID, x.OtherID)
		if x.EnteredByID != nil {
			ids = append(ids, *x.EnteredByID)
		}
	}
	names := r.staffNames(ctx, ids)
	for i := range rows {
		rows[i].CollectorName = names[rows[i].CollectorID]
		if rows[i].Kind == "TRANSFER" {
			rows[i].Party = "To " + names[rows[i].OtherID]
		}
		if rows[i].EnteredByID != nil {
			rows[i].EnteredBy = names[*rows[i].EnteredByID]
		}
	}
	return rows, nil
}

// fillEnteredBy names who entered each late record: the staff member, or
// "DairyGo support" for a platform operator.
func (r *Repository) fillEnteredBy(ctx context.Context, entries []*LateEntry) {
	ids := []uint{}
	for _, e := range entries {
		if e.EnteredByID != nil {
			ids = append(ids, *e.EnteredByID)
		}
	}
	if len(ids) == 0 {
		return
	}
	var rows []struct {
		ID       uint
		Name     string
		Platform bool
	}
	if err := r.db.WithContext(ctx).Table("users u").
		Select("u.id, "+staffNameSQL+" AS name, (u.is_super_user AND u.sacco_id IS NULL) AS platform").
		Joins("LEFT JOIN user_profiles p ON p.user_id = u.id").
		Where("u.id IN ?", ids).Scan(&rows).Error; err != nil {
		return
	}
	names := make(map[uint]string, len(rows))
	for _, x := range rows {
		names[x.ID] = x.Name
		if x.Platform {
			names[x.ID] = "DairyGo support"
		}
	}
	for _, e := range entries {
		if e.EnteredByID != nil {
			e.EnteredByName = names[*e.EnteredByID]
		}
	}
}
