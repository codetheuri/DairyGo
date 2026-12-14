package dashboard

import (
	"context"
	"fmt"
	"strings"
	"time"

	"gorm.io/gorm"

	"github.com/codetheuri/tusk/internal/middleware"
	"github.com/codetheuri/tusk/pkg/sms"
)

// Who has recorded today. The Sacco's milk is only in DairyGo if every
// collector records it, so the admin's Home lists each collector and what
// they have saved for the day, and a short SMS goes once a day to the
// numbers in Settings (the chairman, the manager) saying who has not.
//
// A collector here is active staff who may record milk
// (milk.collections.create) and either may not manage records (so recording
// is their job) or recorded in the last recentDays days (an administrator
// who records). Permissions decide, never the role's name.

// recentDays is how far back "has been recording" and "farmers who bring
// milk" look.
const recentDays = 30

// The permissions that say who records (collection module; repeated here
// so the dashboard does not import it).
const (
	permRecordMilk  = "milk.collections.create"
	permManageMilk  = "milk.collections.manage"
	staffNameColumn = "COALESCE(NULLIF(TRIM(COALESCE(p.first_name, '') || ' ' || COALESCE(p.last_name, '')), ''), u.username)"
)

// CollectorRecording is what one collector saved for the day.
type CollectorRecording struct {
	ID          uint       `json:"id"`
	Name        string     `json:"name"`
	Intakes     int        `json:"intakes"`
	Litres      float64    `json:"litres" doc:"Litres taken in from farmers"`
	Farmers     int        `json:"farmers"`
	Sales       int        `json:"sales"`
	SoldLitres  float64    `json:"sold_litres"`
	LastSavedAt *time.Time `json:"last_saved_at,omitempty" doc:"When their latest record for the day was saved"`
	LastDay     *string    `json:"last_day,omitempty" doc:"The latest day they recorded an intake (on or before this day)"`
	Recorded    bool       `json:"recorded" doc:"Saved an intake or a sale for the day"`
}

// RecordingDay is who recorded on a day.
type RecordingDay struct {
	Date          string               `json:"date"`
	Collectors    []CollectorRecording `json:"collectors"`
	Recorded      int                  `json:"recorded" doc:"Collectors who saved something for the day"`
	Litres        float64              `json:"litres"`
	Farmers       int                  `json:"farmers" doc:"Farmers whose milk was recorded for the day"`
	RecentFarmers int                  `json:"recent_farmers" doc:"Farmers who brought milk in the 30 days before"`
}

// Recording works out who recorded on day for a Sacco.
func (r *Repository) Recording(ctx context.Context, saccoID string, day time.Time) (*RecordingDay, error) {
	d := day.Format(dateLayout)
	since := day.AddDate(0, 0, -recentDays).Format(dateLayout)
	db := r.db.WithContext(ctx)
	args := map[string]any{"sacco": saccoID, "day": d, "since": since, "rec": permRecordMilk, "man": permManageMilk}

	var staff []struct {
		ID   uint
		Name string
	}
	err := db.Raw(`
SELECT u.id, `+staffNameColumn+` AS name
  FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
 WHERE u.sacco_id = @sacco AND u.is_active
   AND EXISTS (SELECT 1 FROM user_roles ur JOIN role_permissions rp ON rp.role_id = ur.role_id
                WHERE ur.user_id = u.id AND rp.permission_name = @rec)
   AND (NOT EXISTS (SELECT 1 FROM user_roles ur JOIN role_permissions rp ON rp.role_id = ur.role_id
                     WHERE ur.user_id = u.id AND rp.permission_name = @man)
        OR EXISTS (SELECT 1 FROM milk_collections c WHERE c.collector_id = u.id AND c.deleted_at IS NULL
                     AND c.collection_date BETWEEN @since AND @day)
        OR EXISTS (SELECT 1 FROM milk_sales s WHERE s.collector_id = u.id AND s.deleted_at IS NULL
                     AND s.sale_date BETWEEN @since AND @day))
 ORDER BY name`, args).Scan(&staff).Error
	if err != nil {
		return nil, err
	}

	var intakes []struct {
		CollectorID uint
		N, Farmers  int
		Litres      float64
		Last        *time.Time
	}
	if err := db.Raw(`
SELECT collector_id, COUNT(*) AS n, COUNT(DISTINCT member_id) AS farmers,
       COALESCE(SUM(quantity_litres), 0) AS litres, MAX(created_at) AS last
  FROM milk_collections
 WHERE sacco_id = @sacco AND collection_date = @day AND deleted_at IS NULL
 GROUP BY collector_id`, args).Scan(&intakes).Error; err != nil {
		return nil, err
	}
	var sales []struct {
		CollectorID uint
		N           int
		Litres      float64
		Last        *time.Time
	}
	if err := db.Raw(`
SELECT collector_id, COUNT(*) AS n, COALESCE(SUM(quantity_litres), 0) AS litres, MAX(created_at) AS last
  FROM milk_sales
 WHERE sacco_id = @sacco AND sale_date = @day AND deleted_at IS NULL AND voided_at IS NULL
 GROUP BY collector_id`, args).Scan(&sales).Error; err != nil {
		return nil, err
	}
	var lastDays []struct {
		CollectorID uint
		Last        time.Time
	}
	if err := db.Raw(`
SELECT collector_id, MAX(collection_date) AS last
  FROM milk_collections
 WHERE sacco_id = @sacco AND collection_date <= @day AND deleted_at IS NULL
 GROUP BY collector_id`, args).Scan(&lastDays).Error; err != nil {
		return nil, err
	}
	var farmers struct{ Today, Recent int }
	if err := db.Raw(`
SELECT COUNT(DISTINCT member_id) FILTER (WHERE collection_date = @day) AS today,
       COUNT(DISTINCT member_id) FILTER (WHERE collection_date < @day) AS recent
  FROM milk_collections
 WHERE sacco_id = @sacco AND collection_date BETWEEN @since AND @day AND deleted_at IS NULL`, args).Scan(&farmers).Error; err != nil {
		return nil, err
	}

	out := &RecordingDay{Date: d, Collectors: []CollectorRecording{}, Farmers: farmers.Today, RecentFarmers: farmers.Recent}
	byID := map[uint]*CollectorRecording{}
	add := func(id uint, name string) *CollectorRecording {
		if c, ok := byID[id]; ok {
			return c
		}
		out.Collectors = append(out.Collectors, CollectorRecording{ID: id, Name: name})
		c := &out.Collectors[len(out.Collectors)-1]
		byID[id] = c
		return c
	}
	for _, s := range staff {
		add(s.ID, s.Name)
	}
	// Anyone else who saved something for the day (a deactivated collector,
	// an administrator) is listed too, after the collectors.
	extra := []uint{}
	for _, x := range intakes {
		if _, ok := byID[x.CollectorID]; !ok {
			extra = append(extra, x.CollectorID)
		}
	}
	for _, x := range sales {
		if _, ok := byID[x.CollectorID]; !ok {
			extra = append(extra, x.CollectorID)
		}
	}
	if len(extra) > 0 {
		var names []struct {
			ID   uint
			Name string
		}
		if err := db.Raw(`SELECT u.id, `+staffNameColumn+` AS name FROM users u
			LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id IN ?`, extra).Scan(&names).Error; err != nil {
			return nil, err
		}
		for _, n := range names {
			add(n.ID, n.Name)
		}
	}
	// Pointers into out.Collectors stay valid: nothing is appended below.
	byID = map[uint]*CollectorRecording{}
	for i := range out.Collectors {
		byID[out.Collectors[i].ID] = &out.Collectors[i]
	}
	later := func(a, b *time.Time) *time.Time {
		if a == nil || (b != nil && b.After(*a)) {
			return b
		}
		return a
	}
	for _, x := range intakes {
		if c := byID[x.CollectorID]; c != nil {
			c.Intakes, c.Farmers, c.Litres = x.N, x.Farmers, round2(x.Litres)
			c.LastSavedAt = later(c.LastSavedAt, x.Last)
			out.Litres += x.Litres
		}
	}
	for _, x := range sales {
		if c := byID[x.CollectorID]; c != nil {
			c.Sales, c.SoldLitres = x.N, round2(x.Litres)
			c.LastSavedAt = later(c.LastSavedAt, x.Last)
		}
	}
	for _, x := range lastDays {
		if c := byID[x.CollectorID]; c != nil {
			last := x.Last.Format(dateLayout)
			c.LastDay = &last
		}
	}
	for i := range out.Collectors {
		c := &out.Collectors[i]
		c.Recorded = c.Intakes > 0 || c.Sales > 0
		if c.Recorded {
			out.Recorded++
		}
	}
	out.Litres = round2(out.Litres)
	return out, nil
}

// Recording is who recorded on day (default today) in the caller's Sacco.
func (s *Service) Recording(ctx context.Context, date string) (*RecordingDay, error) {
	saccoID, ok := middleware.GetSaccoID(ctx)
	if !ok || saccoID == "" {
		return nil, fmt.Errorf("sacco context is required")
	}
	day := time.Now()
	if strings.TrimSpace(date) != "" {
		var err error
		if day, err = time.ParseInLocation(dateLayout, strings.TrimSpace(date), time.Local); err != nil {
			return nil, fmt.Errorf("date must be YYYY-MM-DD")
		}
	}
	if day.Format(dateLayout) > time.Now().Format(dateLayout) {
		return nil, fmt.Errorf("choose today or an earlier day")
	}
	return s.repo.Recording(ctx, saccoID, day)
}

// RecordingSMS is the daily message: who has recorded so far today.
func RecordingSMS(sacco string, at time.Time, d *RecordingDay) string {
	when := at.Format("Mon 2 Jan, 15:04")
	total := len(d.Collectors)
	var missing []string
	for _, c := range d.Collectors {
		if !c.Recorded {
			missing = append(missing, firstName(c.Name))
		}
	}
	var b strings.Builder
	fmt.Fprintf(&b, "%s, %s: ", sacco, when)
	switch {
	case total == 0:
		b.WriteString("no collectors are set up in DairyGo.")
	case d.Recorded == 0:
		fmt.Fprintf(&b, "no collector has recorded milk in DairyGo today (0 of %d).", total)
	case len(missing) == 0:
		fmt.Fprintf(&b, "all %d collectors have recorded: %s L from %d farmers.", total, litres(d.Litres), d.Farmers)
	default:
		fmt.Fprintf(&b, "%d of %d collectors have recorded: %s L from %d farmers.", d.Recorded, total, litres(d.Litres), d.Farmers)
	}
	if len(missing) > 0 && total > 0 {
		fmt.Fprintf(&b, " Nothing yet from: %s.", strings.Join(missing, ", "))
	}
	if d.RecentFarmers > 0 && d.Farmers < d.RecentFarmers {
		fmt.Fprintf(&b, " %d farmers brought milk in the last 30 days.", d.RecentFarmers)
	}
	return b.String()
}

func firstName(name string) string {
	if f := strings.Fields(name); len(f) > 0 {
		return f[0]
	}
	return name
}

func litres(v float64) string {
	if v == float64(int64(v)) {
		return fmt.Sprintf("%d", int64(v))
	}
	return fmt.Sprintf("%.1f", v)
}

// SendRecordingSMS sends the daily recording SMS for every active Sacco whose
// hour has come and that has not had it today. A Sacco is claimed (its
// sent day set) before sending, so a restart or two API copies never send
// it twice. Returns how many Saccos were sent it.
func SendRecordingSMS(ctx context.Context, db *gorm.DB, sender *sms.Service, now time.Time) (int, error) {
	today := now.Format(dateLayout)
	var due []struct {
		SaccoID string
		Name    string
		Phones  string
	}
	if err := db.WithContext(ctx).Raw(`
SELECT st.sacco_id, s.name, st.recording_sms_phones AS phones
  FROM sacco_settings st JOIN saccos s ON s.id = st.sacco_id
 WHERE s.deleted_at IS NULL AND s.status = 'ACTIVE'
   AND COALESCE(st.recording_sms_phones, '') <> ''
   AND st.recording_sms_hour <= ?
   AND (st.recording_sms_sent_on IS NULL OR st.recording_sms_sent_on < ?)`, now.Hour(), today).
		Scan(&due).Error; err != nil {
		return 0, err
	}
	repo := NewRepository(db)
	sent := 0
	for _, s := range due {
		claim := db.WithContext(ctx).Exec(`UPDATE sacco_settings SET recording_sms_sent_on = ?
			WHERE sacco_id = ? AND (recording_sms_sent_on IS NULL OR recording_sms_sent_on < ?)`, today, s.SaccoID, today)
		if claim.Error != nil {
			return sent, claim.Error
		}
		if claim.RowsAffected == 0 {
			continue // another copy of the API took it
		}
		day, err := repo.Recording(ctx, s.SaccoID, now)
		if err != nil {
			return sent, err
		}
		msg := RecordingSMS(strings.Join(strings.Fields(s.Name), " "), now, day)
		saccoID := s.SaccoID
		for _, phone := range strings.Split(s.Phones, ",") {
			if p := strings.TrimSpace(phone); p != "" {
				_, _ = sender.SendSync(ctx, &saccoID, p, msg)
			}
		}
		sent++
	}
	return sent, nil
}
