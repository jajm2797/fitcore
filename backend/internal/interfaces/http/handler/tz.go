package handler

import (
	"errors"
	"net/http"
	"strings"
	"time"
)

func parseTimezoneParam(r *http.Request) (*time.Location, error) {
	rawTZ := strings.TrimSpace(r.URL.Query().Get("tz"))
	if rawTZ == "" {
		return time.UTC, nil
	}
	if strings.EqualFold(rawTZ, "local") {
		return nil, errors.New("invalid timezone")
	}
	loc, err := time.LoadLocation(rawTZ)
	if err != nil {
		return nil, errors.New("invalid timezone")
	}
	return loc, nil
}

func parseLocalDateAndTZ(r *http.Request) (time.Time, *time.Location, error) {
	loc, err := parseTimezoneParam(r)
	if err != nil {
		return time.Time{}, nil, err
	}

	rawDate := strings.TrimSpace(r.URL.Query().Get("date"))
	if rawDate == "" {
		return time.Now().In(loc), loc, nil
	}

	parsed, err := time.ParseInLocation("2006-01-02", rawDate, loc)
	if err != nil {
		return time.Time{}, nil, errors.New("date must be YYYY-MM-DD")
	}
	return parsed, loc, nil
}
