package sacco

import "testing"

func TestRecordingPhones(t *testing.T) {
	tests := []struct {
		in, want string
		wantNil  bool
		wantErr  bool
	}{
		{in: "0712345678", want: "0712345678"},
		{in: "0712345678, +254722000111\n0733-000-111", want: "0712345678, +254722000111, 0733000111"},
		{in: "0712345678 0712345678", want: "0712345678"},
		{in: "  ", wantNil: true},
		{in: "07123", wantErr: true},
		{in: "07123abc89", wantErr: true},
		{in: "0711111111,0722222222,0733333333,0744444444,0755555555,0766666666", wantErr: true},
	}
	for _, tt := range tests {
		got, err := recordingPhones(tt.in)
		if (err != nil) != tt.wantErr {
			t.Fatalf("%q: err = %v, wantErr %v", tt.in, err, tt.wantErr)
		}
		if tt.wantErr {
			continue
		}
		if (got == nil) != tt.wantNil {
			t.Fatalf("%q: got %v, wantNil %v", tt.in, got, tt.wantNil)
		}
		if got != nil && *got != tt.want {
			t.Errorf("%q: got %q, want %q", tt.in, *got, tt.want)
		}
	}
}
