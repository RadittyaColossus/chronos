package models

import (
	"time"
)

// Template matches the Flutter CameraTemplate model + Vue panel data
type Template struct {
	ID        string    `json:"id" gorm:"primaryKey"`
	Name      string    `json:"name"`
	IsActive  bool      `json:"is_active" gorm:"default:false"`

	// Style configurations
	BoxColor    string  `json:"box_color" gorm:"default:#1C1C1E"`
	BoxGradient string  `json:"box_gradient" gorm:"default:"` // e.g., 'linear-gradient(135deg, #1C1C1E, #3B82F6)'
	AccentColor string  `json:"accent_color" gorm:"default:#3B82F6"`
	TextColor   string  `json:"text_color" gorm:"default:#FFFFFF"`
	PicColor    string  `json:"pic_color" gorm:"default:#FFD700"`
	BoxOpacity  float64 `json:"box_opacity" gorm:"default:0.95"`

	// Visibility toggles
	ShowMap         bool `json:"show_map" gorm:"default:true"`
	ShowLogo        bool `json:"show_logo" gorm:"default:true"`
	ShowTimestamp   bool `json:"show_timestamp" gorm:"default:true"`
	ShowAddress     bool `json:"show_address" gorm:"default:true"`
	ShowCoordinates bool `json:"show_coordinates" gorm:"default:true"`
	ShowPIC         bool `json:"show_pic" gorm:"default:true"`
	ShowWeather     bool `json:"show_weather" gorm:"default:false"`
	ShowSignature   bool `json:"show_signature" gorm:"default:false"`
	ShowVideoWatermark bool `json:"show_video_watermark" gorm:"default:false"`

	// Layout positions (JSON string for flexibility)
	HeaderPosJSON    string `json:"header_pos" gorm:"type:text;default:{}"`
	BodyPosJSON      string `json:"body_pos" gorm:"type:text;default:{}"`
	CustomTextsJSON  string `json:"custom_texts" gorm:"type:text;default:[]"`
	DynamicFieldsJSON string `json:"dynamic_fields" gorm:"type:text;default:[]"` // Fields user must fill (e.g. Nama Proyek)

	// Logo (Base64 data URL or path)
	LogoUrl string `json:"logo_url" gorm:"type:text"`

	// Timestamps
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}
