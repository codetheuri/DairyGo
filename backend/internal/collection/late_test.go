package collection

import (
	"errors"
	"testing"
	"time"
)

func TestRecordDay(t *testing.T) {
	day := func(s string) time.Time { d, _ := time.Parse(dateLayout, s); return d }
	reason := func(s string) *string { return &s }
	const today = "2026-10-02"
	tests := []struct {
		name      string
		day       string
		who       rights
		forOther  bool
		reason    *string
		wantLate  bool
		wantErr   bool
		forbidden bool
	}{
		{name: "today, staff", day: today},
		{name: "today, support", day: today, who: rightsPlatform},
		{name: "today, admin, own", day: today, who: rightsSacco},
		{name: "future, staff", day: "2026-10-03", wantErr: true},
		{name: "future, support", day: "2026-10-03", who: rightsPlatform, reason: reason("phone off"), wantErr: true},
		{name: "future, admin", day: "2026-10-03", who: rightsSacco, reason: reason("phone off"), wantErr: true},
		{name: "yesterday, staff", day: "2026-10-01", wantErr: true, forbidden: true},
		{name: "yesterday, staff with a reason", day: "2026-10-01", reason: reason("phone off"), wantErr: true, forbidden: true},
		{name: "today for another, staff", day: today, forOther: true, reason: reason("phone off"), wantErr: true, forbidden: true},
		{name: "yesterday, support with a reason", day: "2026-10-01", who: rightsPlatform, reason: reason("Collector's phone was off"), wantLate: true},
		{name: "yesterday, support without a reason", day: "2026-10-01", who: rightsPlatform, wantErr: true},
		{name: "yesterday, support, blank reason", day: "2026-10-01", who: rightsPlatform, reason: reason("  "), wantErr: true},
		{name: "long ago, support", day: "2026-01-02", who: rightsPlatform, reason: reason("From the paper book"), wantLate: true},
		{name: "yesterday, admin with a reason", day: "2026-10-01", who: rightsSacco, forOther: true, reason: reason("From the paper book"), wantLate: true},
		{name: "yesterday, admin without a reason", day: "2026-10-01", who: rightsSacco, forOther: true, wantErr: true},
		{name: "31 days back, admin", day: "2026-09-01", who: rightsSacco, reason: reason("From the paper book"), wantLate: true},
		{name: "32 days back, admin", day: "2026-08-31", who: rightsSacco, reason: reason("From the paper book"), wantErr: true, forbidden: true},
		{name: "today for another, admin with a reason", day: today, who: rightsSacco, forOther: true, reason: reason("Her phone is broken"), wantLate: true},
		{name: "today for another, admin without a reason", day: today, who: rightsSacco, forOther: true, wantErr: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			why, err := recordDay(day(tt.day), today, tt.who, tt.forOther, tt.reason, "milk")
			if (err != nil) != tt.wantErr {
				t.Fatalf("err = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.forbidden != errors.Is(err, ErrForbidden) {
				t.Errorf("forbidden = %v, want %v (%v)", errors.Is(err, ErrForbidden), tt.forbidden, err)
			}
			if (why != nil) != tt.wantLate {
				t.Errorf("late = %v, want %v", why, tt.wantLate)
			}
		})
	}
}
