package handler

import (
	"errors"
	"fmt"
	"net/http"
	"strconv"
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

// parseTimezoneOrOffset resolves a time.Location from either ?tz=IANA_TZ or ?tz_offset=MINUTES|±HH:MM.
func parseTimezoneOrOffset(r *http.Request) (*time.Location, error) {
	if strings.TrimSpace(r.URL.Query().Get("tz")) != "" {
		return parseTimezoneParam(r)
	}
	rawOffset := strings.TrimSpace(r.URL.Query().Get("tz_offset"))
	if rawOffset == "" {
		return time.UTC, nil
	}
	if minutes, err := strconv.Atoi(rawOffset); err == nil {
		if minutes < -720 || minutes > 840 {
			return nil, errors.New("tz_offset must be between -720 and 840 minutes")
		}
		return time.FixedZone(fmt.Sprintf("UTC%+d", minutes/60), minutes*60), nil
	}
	if t, err := time.Parse("-07:00", rawOffset); err == nil {
		_, offsetSec := t.Zone()
		return time.FixedZone(rawOffset, offsetSec), nil
	}
	return nil, errors.New("invalid tz_offset")
}
