package models

import "time"

// Rating replica la tabla `ratings`.
type Rating struct {
	ID               int64   `gorm:"primaryKey" json:"id"`
	ServiceRequestID int64   `gorm:"column:service_request_id" json:"service_request_id"`
	RaterID          int64   `gorm:"column:rater_id" json:"rater_id"`
	Score            int     `gorm:"column:score" json:"score"`
	Comment          *string `gorm:"column:comment" json:"comment"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	ServiceRequest *ServiceRequest `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`
	Rater          *User           `gorm:"foreignKey:RaterID;references:ID" json:"-"`
}

func (Rating) TableName() string { return "ratings" }
