package dashboard

import (
	"strings"
	"testing"
	"time"
)

func TestRecordingSMS(t *testing.T) {
	at := time.Date(2026, 12, 15, 11, 0, 0, 0, time.Local)
	c := func(name string, recorded bool) CollectorRecording {
		return CollectorRecording{Name: name, Recorded: recorded}
	}
	tests := []struct {
		name string
		day  RecordingDay
		want []string
		not  []string
	}{
		{
			name: "nobody",
			day:  RecordingDay{Collectors: []CollectorRecording{c("Simon Mwangi", false), c("Wambua", false)}, RecentFarmers: 56},
			want: []string{"Maru Dairy, Tue 15 Dec, 11:00", "no collector has recorded milk in DairyGo today (0 of 2)", "Nothing yet from: Simon, Wambua.", "56 farmers brought milk"},
		},
		{
			name: "some",
			day:  RecordingDay{Collectors: []CollectorRecording{c("Simon Mwangi", true), c("Wambua", false)}, Recorded: 1, Litres: 312.5, Farmers: 30, RecentFarmers: 56},
			want: []string{"1 of 2 collectors have recorded: 312.5 L from 30 farmers.", "Nothing yet from: Wambua."},
		},
		{
			name: "all",
			day:  RecordingDay{Collectors: []CollectorRecording{c("Simon", true), c("Wambua", true)}, Recorded: 2, Litres: 640, Farmers: 56, RecentFarmers: 56},
			want: []string{"all 2 collectors have recorded: 640 L from 56 farmers."},
			not:  []string{"Nothing yet", "brought milk"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := RecordingSMS("Maru Dairy", at, &tt.day)
			for _, w := range tt.want {
				if !strings.Contains(got, w) {
					t.Errorf("missing %q in %q", w, got)
				}
			}
			for _, w := range tt.not {
				if strings.Contains(got, w) {
					t.Errorf("unexpected %q in %q", w, got)
				}
			}
		})
	}
}
