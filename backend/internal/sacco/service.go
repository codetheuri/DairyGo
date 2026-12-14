package sacco

import (
	"context"
	"fmt"
	"math"
	"strings"

	"github.com/google/uuid"
	"golang.org/x/crypto/bcrypt"

	"github.com/codetheuri/tusk/internal/auth"
	"github.com/codetheuri/tusk/internal/middleware"
	"github.com/codetheuri/tusk/pkg/audit"
	"github.com/codetheuri/tusk/pkg/query"
)

type Service struct {
	repo *Repository
}

func NewService(repo *Repository) *Service {
	return &Service{repo: repo}
}

// CreateSacco provisions a new Sacco tenant, default settings, and initial Administrator account.
func (s *Service) CreateSacco(ctx context.Context, req *CreateSaccoRequest) (*Sacco, *auth.User, error) {
	code := strings.ToUpper(strings.TrimSpace(req.Code))
	if code == "" {
		return nil, nil, fmt.Errorf("sacco code is required")
	}

	existing, err := s.repo.FindByCode(ctx, code)
	if err == nil && existing != nil {
		return nil, nil, fmt.Errorf("sacco code '%s' already exists", code)
	}

	hash, err := bcrypt.GenerateFromPassword([]byte(req.AdminUser.Password), bcrypt.DefaultCost)
	if err != nil {
		return nil, nil, fmt.Errorf("failed to process admin password: %w", err)
	}

	saccoID := uuid.New().String()

	sacco := &Sacco{
		ID:      saccoID,
		Code:    code,
		Name:    strings.TrimSpace(req.Name),
		Email:   req.Email,
		Phone:   req.Phone,
		Address: req.Address,
		Status:  StatusActive,
	}

	settings := &SaccoSettings{
		SaccoID:  saccoID,
		Currency: "KES",
		MilkUnit: "LITRES",
	}

	adminUser := &auth.User{
		SaccoID:    &saccoID,
		Username:   strings.TrimSpace(req.AdminUser.Username),
		Email:      strings.TrimSpace(req.AdminUser.Email),
		Phone:      req.AdminUser.Phone,
		Password:   string(hash),
		IsActive:   true,
		IsVerified: true,
	}

	adminProfile := &auth.UserProfile{
		FirstName: "Admin",
		LastName:  req.Name,
	}

	if err := s.repo.Create(ctx, sacco, adminUser, adminProfile, settings, middleware.GetUserID(ctx)); err != nil {
		return nil, nil, err
	}

	sacco.Settings = settings
	return sacco, adminUser, nil
}

func (s *Service) GetSaccoByID(ctx context.Context, id string) (*Sacco, error) {
	if strings.TrimSpace(id) == "" {
		return nil, fmt.Errorf("sacco id is required")
	}
	return s.repo.FindByID(ctx, id)
}

func (s *Service) ListSaccos(ctx context.Context, q query.Query) ([]Sacco, query.Meta, error) {
	return s.repo.List(ctx, q)
}

func (s *Service) UpdateSacco(ctx context.Context, id string, req *UpdateSaccoRequest) (*Sacco, error) {
	sacco, err := s.repo.FindByID(ctx, id)
	if err != nil {
		return nil, err
	}

	if req.Name != nil {
		sacco.Name = strings.TrimSpace(*req.Name)
	}
	if req.Email != nil {
		sacco.Email = req.Email
	}
	if req.Phone != nil {
		sacco.Phone = req.Phone
	}
	if req.Address != nil {
		sacco.Address = req.Address
	}

	if err := s.repo.Update(ctx, sacco); err != nil {
		return nil, fmt.Errorf("failed to update sacco: %w", err)
	}

	return sacco, nil
}

// UpdateStatus activates, deactivates or suspends a Sacco. Users of a Sacco
// that is not ACTIVE are refused at login and on every request.
func (s *Service) UpdateStatus(ctx context.Context, id string, status Status, reason *string) error {
	if status != StatusActive && status != StatusInactive && status != StatusSuspended {
		return fmt.Errorf("invalid status: %s", status)
	}
	entry := audit.Entry{
		SaccoID: id, EntityType: "sacco", EntityID: id, Action: audit.ActionStatus,
		ActorID: middleware.GetUserID(ctx), Reason: reason, NewValues: map[string]any{"status": status},
	}
	return s.repo.UpdateStatus(ctx, id, status, entry)
}

func (s *Service) GetSettings(ctx context.Context, saccoID string) (*SaccoSettings, error) {
	if strings.TrimSpace(saccoID) == "" {
		return nil, fmt.Errorf("sacco id is required")
	}
	return s.repo.GetSettings(ctx, saccoID)
}

func (s *Service) UpdateSettings(ctx context.Context, saccoID string, req *UpdateSettingsRequest) (*SaccoSettings, error) {
	settings, err := s.repo.GetSettings(ctx, saccoID)
	if err != nil {
		return nil, err
	}

	if req.Currency != nil {
		settings.Currency = strings.ToUpper(strings.TrimSpace(*req.Currency))
	}
	if req.MilkUnit != nil {
		settings.MilkUnit = strings.ToUpper(strings.TrimSpace(*req.MilkUnit))
	}
	if req.MorningCutoffTime != nil {
		settings.MorningCutoffTime = req.MorningCutoffTime
	}
	if req.EveningCutoffTime != nil {
		settings.EveningCutoffTime = req.EveningCutoffTime
	}
	if req.ReconciliationToleranceLitres != nil {
		if *req.ReconciliationToleranceLitres < 0 {
			return nil, fmt.Errorf("reconciliation_tolerance_litres cannot be negative")
		}
		settings.ReconciliationToleranceLitres = *req.ReconciliationToleranceLitres
	}
	if req.InactiveAfterDays != nil {
		if *req.InactiveAfterDays < 0 || *req.InactiveAfterDays > 365 {
			return nil, fmt.Errorf("inactive_after_days must be between 0 (never) and 365")
		}
		settings.InactiveAfterDays = *req.InactiveAfterDays
	}
	if req.AdvanceMaxPerPeriod != nil {
		if *req.AdvanceMaxPerPeriod < 0 {
			return nil, fmt.Errorf("advance_max_per_period cannot be negative")
		}
		if *req.AdvanceMaxPerPeriod == 0 {
			settings.AdvanceMaxPerPeriod = nil
		} else {
			limit := math.Round(*req.AdvanceMaxPerPeriod*100) / 100
			settings.AdvanceMaxPerPeriod = &limit
		}
	}
	if req.AdvanceFromDay != nil {
		day := *req.AdvanceFromDay
		if day < 0 || day > 31 {
			return nil, fmt.Errorf("advance_from_day must be between 1 and 31 (0 = any day)")
		}
		settings.AdvanceFromDay = nil
		if day > 0 {
			settings.AdvanceFromDay = &day
		}
	}
	if req.AdvanceMilkPercent != nil {
		pct := *req.AdvanceMilkPercent
		if pct < 0 || pct > 100 {
			return nil, fmt.Errorf("advance_milk_percent must be between 1 and 100 (0 = no milk check)")
		}
		settings.AdvanceMilkPercent = nil
		if pct > 0 {
			settings.AdvanceMilkPercent = &pct
		}
	}

	if req.RecordingSMSPhones != nil {
		phones, err := recordingPhones(*req.RecordingSMSPhones)
		if err != nil {
			return nil, err
		}
		settings.RecordingSMSPhones = phones
	}
	if req.RecordingSMSHour != nil {
		if *req.RecordingSMSHour < 0 || *req.RecordingSMSHour > 23 {
			return nil, fmt.Errorf("recording_sms_hour must be between 0 and 23")
		}
		settings.RecordingSMSHour = *req.RecordingSMSHour
	}

	if err := s.repo.UpdateSettings(ctx, settings); err != nil {
		return nil, fmt.Errorf("failed to update settings: %w", err)
	}

	return settings, nil
}

// maxRecordingPhones bounds who gets the daily recording SMS (each costs).
const maxRecordingPhones = 5

// recordingPhones checks the numbers for the daily recording SMS, given
// separated by commas, spaces or new lines, and returns them joined by
// ", " (nil when none).
func recordingPhones(raw string) (*string, error) {
	fields := strings.FieldsFunc(raw, func(r rune) bool {
		return r == ',' || r == ';' || r == '\n' || r == ' ' || r == '\t'
	})
	seen := map[string]bool{}
	var phones []string
	for _, f := range fields {
		p := strings.ReplaceAll(f, "-", "")
		digits := strings.TrimPrefix(p, "+")
		if len(digits) < 9 || len(digits) > 13 || strings.Trim(digits, "0123456789") != "" {
			return nil, fmt.Errorf("%q is not a phone number (e.g. 0712345678)", f)
		}
		if !seen[p] {
			seen[p] = true
			phones = append(phones, p)
		}
	}
	if len(phones) > maxRecordingPhones {
		return nil, fmt.Errorf("at most %d numbers get the daily recording SMS", maxRecordingPhones)
	}
	if len(phones) == 0 {
		return nil, nil
	}
	joined := strings.Join(phones, ", ")
	return &joined, nil
}
