package collection

import (
	"context"
	"time"

	"github.com/danielgtaylor/huma/v2"

	"github.com/codetheuri/tusk/pkg/response"
)

// Sacco administrators correcting earlier days from the app (late.go,
// reassign.go). Entering a missed record goes through the ordinary record
// endpoints with collector_id, a past date and late_reason; these list the
// collectors and records to choose from, move records, and list what was
// entered late.

type CollectorsInput struct{}

type EarlierCollectorsData struct {
	Collectors []TransferRecipient `json:"collectors"`
	// EarliestDay is the first day the caller may enter or move; empty for
	// DairyGo support (any day).
	EarliestDay string `json:"earliest_day,omitempty" doc:"The first day a Sacco administrator may enter or move (YYYY-MM-DD)"`
	DaysBack    int    `json:"days_back"`
}

type CollectorsOutput struct {
	Body response.Data[EarlierCollectorsData]
}

// Collectors lists the Sacco's active staff who record milk: the people a
// record entered late, or moved, can belong to.
func (h *Handler) Collectors(ctx context.Context, _ *CollectorsInput) (*CollectorsOutput, error) {
	list, err := h.service.Collectors(ctx)
	if err != nil {
		return nil, toHTTPError(err)
	}
	if list == nil {
		list = []TransferRecipient{}
	}
	out := &CollectorsOutput{}
	out.Body.Success = true
	out.Body.Message = "Collectors"
	out.Body.Data = EarlierCollectorsData{
		Collectors:  list,
		EarliestDay: earliestDay(time.Now().Format(dateLayout)),
		DaysBack:    LateDaysBack,
	}
	return out, nil
}

type SaccoCollectorDayInput struct {
	CollectorID uint   `query:"collector_id" required:"true" doc:"The account to list"`
	Date        string `query:"date" doc:"The day, YYYY-MM-DD (default today)"`
}

type EarlierDayRecordsData struct {
	Records []DayRecord `json:"records"`
}

type SaccoCollectorDayOutput struct {
	Body response.Data[EarlierDayRecordsData]
}

// CollectorDay lists what one account saved on a day, to choose what to move.
func (h *Handler) CollectorDay(ctx context.Context, in *SaccoCollectorDayInput) (*SaccoCollectorDayOutput, error) {
	day := time.Now()
	if in.Date != "" {
		var err error
		if day, err = time.ParseInLocation(dateLayout, in.Date, time.Local); err != nil {
			return nil, huma.Error400BadRequest("date must be YYYY-MM-DD")
		}
	}
	records, err := h.service.CollectorDay(ctx, in.CollectorID, day)
	if err != nil {
		return nil, toHTTPError(err)
	}
	if records == nil {
		records = []DayRecord{}
	}
	out := &SaccoCollectorDayOutput{}
	out.Body.Success = true
	out.Body.Message = "Records"
	out.Body.Data.Records = records
	return out, nil
}

type MoveRecordsInput struct {
	Body ReassignRequest
}

type MoveRecordsOutput struct {
	Body response.Data[ReassignResult]
}

// MoveRecords moves records to the collector who made them.
func (h *Handler) MoveRecords(ctx context.Context, in *MoveRecordsInput) (*MoveRecordsOutput, error) {
	res, err := h.service.Reassign(ctx, &in.Body)
	if err != nil {
		return nil, toHTTPError(err)
	}
	out := &MoveRecordsOutput{}
	out.Body.Success = true
	out.Body.Message = "Records moved"
	out.Body.Data = *res
	return out, nil
}

type LateRecordsInput struct {
	From string `query:"from" doc:"First day (YYYY-MM-DD) of the records' own days"`
	To   string `query:"to" doc:"Last day (YYYY-MM-DD)"`
}

type EarlierLateRecordsData struct {
	Records []LateRecord `json:"records"`
}

type LateRecordsOutput struct {
	Body response.Data[EarlierLateRecordsData]
}

// LateRecords lists records entered late or for another collector, newest
// first, for the days asked (all when none).
func (h *Handler) LateRecords(ctx context.Context, in *LateRecordsInput) (*LateRecordsOutput, error) {
	for _, d := range []string{in.From, in.To} {
		if d != "" {
			if _, err := time.Parse(dateLayout, d); err != nil {
				return nil, huma.Error400BadRequest("from and to must be YYYY-MM-DD")
			}
		}
	}
	rows, err := h.service.LateRecordsBetween(ctx, in.From, in.To)
	if err != nil {
		return nil, toHTTPError(err)
	}
	if rows == nil {
		rows = []LateRecord{}
	}
	out := &LateRecordsOutput{}
	out.Body.Success = true
	out.Body.Message = "Entered late"
	out.Body.Data.Records = rows
	return out, nil
}
