package models

import (
	"time"
)

type Diagnostic struct {
	ID        uint      `gorm:"primaryKey" json:"id"`
	Latitude  float64   `json:"latitude"`
	Longitude float64   `json:"longitude"`
	Accuracy  float64   `json:"accuracy"` // in meters
	Download  float64   `json:"download"` // in Mbps
	Upload    float64   `json:"upload"`   // in Mbps
	Ping      int       `json:"ping"`     // in ms
	Provider  string    `json:"provider"` // ISP / Provider name
	Device    string    `json:"device"`   // Device info
	CreatedAt time.Time `json:"created_at"`
}
