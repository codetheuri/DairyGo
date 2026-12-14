package collection

import (
	"context"
	"fmt"
	"strings"
	"time"

	"github.com/codetheuri/tusk/internal/middleware"
)

// LateEntry marks a record entered by someone other than its collector or
// after its day: a Sacco administrator filling in a missed day from the
// paper book, or DairyGo support from the platform console. Both fields are
// empty for records a collector makes on the day, and the record's
// collector stays the one the milk belongs to.
type LateEntry struct {
	LateReason  *string `json:"late_reason,omitempty" doc:"Why it was entered late or for another collector"`
	EnteredByID *uint   `json:"entered_by_id,omitempty" doc:"Who entered it: a Sacco administrator or DairyGo support"`
	// EnteredByName is filled on lists: the person's name, or "DairyGo
	// support" for the platform console.
	EnteredByName string `json:"entered_by_name,omitempty" gorm:"-"`
}

// LateDaysBack is how far back a Sacco's own staff may enter a missed day.
// Earlier days are DairyGo support's, from the platform console.
const LateDaysBack = 31

// rights is what a caller may do about days other than today.
type rights int

const (
	rightsStaff    rights = iota // records today, for themselves
	rightsSacco                  // holds milk.records.late: up to LateDaysBack days back, for any collector
	rightsPlatform               // DairyGo support: any earlier day
)

// earliestDay is the first day a Sacco administrator may enter, as a date
// string, counted back from today (also a date string).
func earliestDay(today string) string {
	t, err := time.Parse(dateLayout, today)
	if err != nil {
		return today
	}
	return t.AddDate(0, 0, -LateDaysBack).Format(dateLayout)
}

// recordDay checks the day a milk record is for and who it is for. No one
// records a future day. A collector records today, for themselves; someone
// holding milk.records.late may enter a day up to LateDaysBack back, or
// today for another collector; DairyGo support may enter any earlier day.
// Anything but a collector's own record today needs a reason, which is
// returned for the record. what names the record in messages ("milk", "the
// sale"...).
func recordDay(day time.Time, today string, who rights, forOther bool, reason *string, what string) (*string, error) {
	d := day.Format(dateLayout)
	if who == rightsPlatform {
		forOther = false // support always names the collector; today needs no reason
	}
	switch {
	case d > today:
		return nil, fmt.Errorf("%s cannot be recorded for a future date", what)
	case d == today && !forOther:
		return nil, nil
	case who == rightsStaff && d < today:
		return nil, fmt.Errorf("%w: %s can only be recorded for today. To enter an earlier day, ask your Sacco administrator", ErrForbidden, what)
	case who == rightsStaff:
		return nil, fmt.Errorf("%w: you can only record your own milk", ErrForbidden)
	case who == rightsSacco && d < earliestDay(today):
		return nil, fmt.Errorf("%w: %s for %s is more than %d days ago; ask DairyGo support to enter it", ErrForbidden, what, d, LateDaysBack)
	}
	why := ""
	if reason != nil {
		why = strings.TrimSpace(*reason)
	}
	if len(why) < 3 {
		if d == today {
			return nil, fmt.Errorf("say why %s is being entered for another collector (late_reason)", what)
		}
		return nil, fmt.Errorf("say why %s for %s is being entered late (late_reason)", what, d)
	}
	return &why, nil
}

// rightsOf says what the caller may do about other days and collectors.
func (s *Service) rightsOf(ctx context.Context) (rights, error) {
	if middleware.IsSuperUser(ctx) {
		return rightsPlatform, nil
	}
	may, err := s.authz.UserHasPermission(ctx, middleware.GetUserID(ctx), PermMilkRecordsLate)
	if err != nil || !may {
		return rightsStaff, err
	}
	return rightsSacco, nil
}

// lateEntry checks the day of a new record and who it belongs to and, for a
// record entered late or for another collector, returns what marks it so.
func (s *Service) lateEntry(ctx context.Context, day time.Time, collectorID uint, reason *string, what string) (LateEntry, error) {
	caller := middleware.GetUserID(ctx)
	today := time.Now().Format(dateLayout)
	forOther := collectorID != caller
	who := rightsStaff
	// A collector's own record today is the common case: no lookup.
	if day.Format(dateLayout) != today || forOther || middleware.IsSuperUser(ctx) {
		var err error
		if who, err = s.rightsOf(ctx); err != nil {
			return LateEntry{}, err
		}
	}
	why, err := recordDay(day, today, who, forOther, reason, what)
	if err != nil || why == nil {
		return LateEntry{}, err
	}
	return LateEntry{LateReason: why, EnteredByID: &caller}, nil
}

// collectorFor is who a new record belongs to: the caller, or the active
// staff member they name. DairyGo support (not Sacco staff) always names
// one; a Sacco administrator may name one with milk.records.late, and
// lateEntry then asks for a reason.
func (s *Service) collectorFor(ctx context.Context, chosen *uint) (uint, error) {
	caller := middleware.GetUserID(ctx)
	if middleware.IsSuperUser(ctx) {
		if chosen == nil || *chosen == 0 {
			return 0, fmt.Errorf("choose the collector the milk belongs to (collector_id)")
		}
	} else {
		if chosen == nil || *chosen == 0 || *chosen == caller {
			return caller, nil
		}
		if who, err := s.rightsOf(ctx); err != nil {
			return 0, err
		} else if who != rightsSacco {
			return 0, fmt.Errorf("%w: you can only record your own milk", ErrForbidden)
		}
	}
	staff, err := s.repo.FindTransferRecipient(ctx, *chosen)
	if err != nil {
		return 0, err
	}
	return staff.ID, nil
}

// LateRecords lists the Sacco's records entered after their day.
func (s *Service) LateRecords(ctx context.Context) ([]LateRecord, error) {
	return s.LateRecordsBetween(ctx, "", "")
}

// LateRecordsBetween lists the Sacco's records entered late or for another
// collector whose own day is from..to (either may be empty).
func (s *Service) LateRecordsBetween(ctx context.Context, from, to string) ([]LateRecord, error) {
	saccoID, ok := middleware.GetSaccoID(ctx)
	if !ok || saccoID == "" {
		return nil, fmt.Errorf("sacco context is required")
	}
	return s.repo.LateRecords(ctx, saccoID, from, to)
}

// Collectors lists the Sacco's active staff who record milk, the people a
// late entry can belong to.
func (s *Service) Collectors(ctx context.Context) ([]TransferRecipient, error) {
	return s.repo.ListTransferRecipients(ctx, 0)
}
