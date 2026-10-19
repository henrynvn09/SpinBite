package db

import (
	"reflect"
	"testing"
)

func TestParseCommaSeparated(t *testing.T) {
	tests := []struct {
		name     string
		input    string
		expected []string
	}{
		{
			name:     "empty string",
			input:    "",
			expected: nil,
		},
		{
			name:     "single item",
			input:    "Mexican",
			expected: []string{"Mexican"},
		},
		{
			name:     "multiple items with whitespace",
			input:    "Mexican, Italian,  Vietnamese ",
			expected: []string{"Mexican", "Italian", "Vietnamese"},
		},
		{
			name:     "trailing and leading commas",
			input:    ",Mexican,,Italian,",
			expected: []string{"Mexican", "Italian"},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := parseCommaSeparated(tt.input)
			if len(got) == 0 && len(tt.expected) == 0 {
				return
			}
			if !reflect.DeepEqual(got, tt.expected) {
				t.Errorf("parseCommaSeparated(%q) = %v, want %v", tt.input, got, tt.expected)
			}
		})
	}
}

func TestBuildMapURL(t *testing.T) {
	// 1. Hex feature ID (direct place URL using decimal CID without exposed coordinates)
	u1 := buildMapURL("Taqueria El Paisano", "2911 Lombardy Ln, Dallas, TX 75220", "0x864e9da03b55bfb9:0xd32bffae59149ce", 32.8666788, -96.8763542)
	expected1 := "https://maps.google.com/?cid=951033555642829262"
	if u1 != expected1 {
		t.Errorf("got %q, want %q", u1, expected1)
	}

	// 2. ChIJ standard Place ID
	u2 := buildMapURL("Sydney Opera House", "Bennelong Point, Sydney", "ChIJ3S-JXmauEmsRUcIaWtf4MzE", -33.8567, 151.2152)
	expected2 := "https://www.google.com/maps/search/?api=1&query=Sydney+Opera+House&query_place_id=ChIJ3S-JXmauEmsRUcIaWtf4MzE"
	if u2 != expected2 {
		t.Errorf("got %q, want %q", u2, expected2)
	}

	// 3. Fallback when place ID is sample/custom (omits coordinates from URL)
	u3 := BuildMapURL("The Local Kitchen", "101 Main St", "sample_1", 37.7749, -122.4194)
	expected3 := "https://www.google.com/maps/search/?api=1&query=The+Local+Kitchen%2C+101+Main+St"
	if u3 != expected3 {
		t.Errorf("got %q, want %q", u3, expected3)
	}

	// 4. Custom place ID with no name, address, or coordinates -> returns empty string
	u4 := BuildMapURL("", "", "custom_empty", 0, 0)
	if u4 != "" {
		t.Errorf("got %q, want empty string", u4)
	}
}

func TestRoundCoord(t *testing.T) {
	got := RoundCoord(32.7766666)
	expected := 32.77667
	if got != expected {
		t.Errorf("got %f, want %f", got, expected)
	}
}

func TestExtractCityStateFromAddress(t *testing.T) {
	cases := []struct {
		address  string
		expected string
	}{
		{"Mexican restaurant, Garland, TX 75040", "Garland, TX"},
		{"Main Street Cafe, 627 Main St, Garland, TX 75040", "Garland, TX"},
		{"5431 E Grand Ave, Dallas, TX 75223", "Dallas, TX"},
		{"123 Main St, Richardson, TX 75080-1234", "Richardson, TX"},
		{"No state or zip here", ""},
		{"", ""},
	}

	for _, c := range cases {
		got := ExtractCityStateFromAddress(c.address)
		if got != c.expected {
			t.Errorf("ExtractCityStateFromAddress(%q) = %q, want %q", c.address, got, c.expected)
		}
	}
}


