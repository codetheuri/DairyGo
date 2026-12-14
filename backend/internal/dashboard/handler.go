package dashboard

import (
	"context"

	"github.com/danielgtaylor/huma/v2"

	"github.com/codetheuri/tusk/pkg/logger"
	"github.com/codetheuri/tusk/pkg/response"
)

type Handler struct {
	service *Service
	log     logger.Logger
}

func NewHandler(service *Service, log logger.Logger) *Handler {
	return &Handler{service: service, log: log}
}

func (h *Handler) GetExecutiveDashboard(ctx context.Context, input *ExecutiveDashboardInput) (*ExecutiveDashboardOutput, error) {
	data, err := h.service.GetExecutiveDashboard(ctx, input.Days)
	if err != nil {
		h.log.Error("Failed to generate executive dashboard", err)
		return nil, huma.Error500InternalServerError("Failed to generate executive dashboard", err)
	}

	resp := &ExecutiveDashboardOutput{}
	resp.Body.Success = true
	resp.Body.Message = "Executive dashboard metrics retrieved successfully"
	resp.Body.Data = *data
	return resp, nil
}

func (h *Handler) GetCollectorDashboard(ctx context.Context, input *CollectorDashboardInput) (*CollectorDashboardOutput, error) {
	data, err := h.service.GetCollectorDashboard(ctx, input.Date)
	if err != nil {
		h.log.Error("Failed to generate collector mobile dashboard", err)
		return nil, huma.Error400BadRequest(err.Error(), err)
	}

	resp := &CollectorDashboardOutput{}
	resp.Body.Success = true
	resp.Body.Message = "Collector mobile shift metrics retrieved successfully"
	resp.Body.Data = *data
	return resp, nil
}

type RecordingInput struct {
	Date string `query:"date" doc:"The day, YYYY-MM-DD (default today)"`
}

type RecordingOutput struct {
	Body response.Data[RecordingDay]
}

// Recording lists each collector and what they saved for the day.
func (h *Handler) Recording(ctx context.Context, in *RecordingInput) (*RecordingOutput, error) {
	data, err := h.service.Recording(ctx, in.Date)
	if err != nil {
		return nil, huma.Error400BadRequest(err.Error(), err)
	}
	out := &RecordingOutput{}
	out.Body.Success = true
	out.Body.Message = "Who has recorded"
	out.Body.Data = *data
	return out, nil
}
