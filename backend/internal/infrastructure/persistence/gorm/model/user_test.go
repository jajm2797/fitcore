package model

import (
	"reflect"
	"strings"
	"testing"
)

func TestUserModelMapping(t *testing.T) {
	typ := reflect.TypeOf(UserModel{})
	cases := map[string]string{
		"AuthProvider": "default:'google'",
		"GoogleSub":    "uniqueIndex",
	}
	for field, want := range cases {
		f, _ := typ.FieldByName(field)
		if !strings.Contains(f.Tag.Get("gorm"), want) {
			t.Errorf("%s tag %q missing %q", field, f.Tag.Get("gorm"), want)
		}
	}
	if (UserModel{}).TableName() != "users" {
		t.Error("table name")
	}
}
