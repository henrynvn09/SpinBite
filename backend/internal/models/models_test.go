package models

import (
	"encoding/json"
	"testing"
)

func TestWheelCandidateJSON(t *testing.T) {
	price := 12.50
	c := WheelCandidate{
		ID:          "1",
		Title:       "Banh Mi",
		Subtitle:    "Sandwich",
		Mode:        string(SpinModeDish),
		Rating:      4.9,
		ReviewCount: 150,
		Price:       &price,
		MapURL:      "https://maps.google.com",
	}

	data, err := json.Marshal(c)
	if err != nil {
		t.Fatalf("failed to marshal: %v", err)
	}

	var decoded WheelCandidate
	if err := json.Unmarshal(data, &decoded); err != nil {
		t.Fatalf("failed to unmarshal: %v", err)
	}

	if decoded.Title != "Banh Mi" || decoded.Price == nil || *decoded.Price != 12.50 {
		t.Errorf("decoded struct mismatch: %+v", decoded)
	}
}

func TestHealthResponseJSON(t *testing.T) {
	resp := HealthResponse{
		Status:   "ok",
		Database: "healthy",
		Version:  "1.0.0",
	}
	data, err := json.Marshal(resp)
	if err != nil {
		t.Fatalf("failed to marshal: %v", err)
	}
	var decoded HealthResponse
	if err := json.Unmarshal(data, &decoded); err != nil {
		t.Fatalf("failed to unmarshal: %v", err)
	}
	if decoded.Status != "ok" || decoded.Database != "healthy" {
		t.Errorf("decoded health mismatch: %+v", decoded)
	}
}
