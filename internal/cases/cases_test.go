package cases

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
)

func ids(cs []Case) []string {
	var out []string
	for _, c := range cs {
		out = append(out, c.ID)
	}
	return out
}

func TestSelect(t *testing.T) {
	all := []Case{{ID: "gen/a/x", Topics: []string{"loops"}}, {ID: "gen/a/y", Topics: []string{"locks", "loops"}}, {ID: "gen/ab/z", Topics: []string{"locks"}}, {ID: "p/q", Topics: []string{"io"}}}
	for _, c := range []struct {
		paths, topics []string
		nth           int
		want          []string
	}{
		{nil, nil, 1, []string{"gen/a/x", "gen/a/y", "gen/ab/z", "p/q"}},
		{[]string{"."}, nil, 1, []string{"gen/a/x", "gen/a/y", "gen/ab/z", "p/q"}},
		{[]string{"gen/a"}, nil, 1, []string{"gen/a/x", "gen/a/y"}},
		{[]string{"gen/a/", "p/q"}, nil, 1, []string{"gen/a/x", "gen/a/y", "p/q"}},
		{nil, []string{"locks", "io"}, 1, []string{"gen/a/y", "gen/ab/z", "p/q"}},
		{[]string{"gen"}, []string{"loops"}, 1, []string{"gen/a/x", "gen/a/y"}},
		{nil, nil, 3, []string{"gen/a/x", "p/q"}},
	} {
		if got, err := Select(all, c.paths, c.topics, c.nth); err != nil || !slices.Equal(ids(got), c.want) {
			t.Errorf("%v %v every %d: got %v %v", c.paths, c.topics, c.nth, ids(got), err)
		}
	}
	if _, err := Select(all, []string{"gen", "none"}, nil, 1); err == nil {
		t.Error("a path without a case is no error")
	}
}

func TestCheckTopics(t *testing.T) {
	topics := map[string]string{"loops": "rounds"}
	if err := CheckTopics([]Case{{ID: "a", Topics: []string{"loops"}}}, topics); err != nil {
		t.Error(err)
	}
	for _, c := range []Case{{ID: "a"}, {ID: "a", Topics: []string{"loops", "lops"}}} {
		if err := CheckTopics([]Case{c}, topics); err == nil {
			t.Errorf("%v is no error", c.Topics)
		}
	}
}

// TestKnown: a run differs if a verdict that isn't right is new or another one, needs a reason, or is right by now.
func TestKnown(t *testing.T) {
	file := filepath.Join(t.TempDir(), "known.tsv")
	if k, err := ReadKnown(file); err != nil || len(k) != 0 {
		t.Fatalf("no file: %v %v", k, err)
	}
	if err := (Known{"b": {"proven", "a timer"}, "a": {"possible", ""}, "c": {"proven", ""}}).Write(file); err != nil {
		t.Fatal(err)
	}
	k, err := ReadKnown(file)
	if err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		id      string
		r       Result
		differs bool
	}{
		{"x", Result{"proven", Right, ""}, false},
		{"x", Result{"possible", Open, ""}, true},
		{"a", Result{"possible", Open, ""}, false},
		{"a", Result{"tested", Open, ""}, true},
		{"a", Result{"proven", Right, ""}, true},
		{"b", Result{"proven", Wrong, ""}, false},
		{"c", Result{"proven", Wrong, ""}, true},
	} {
		if got := k.Differs(c.id, c.r); (got != "") != c.differs {
			t.Errorf("%s %+v: %q", c.id, c.r, got)
		}
	}
	k.Update(map[string]Result{"a": {"proven", Right, ""}, "b": {"proven", Wrong, ""}, "c": {"bug", Wrong, ""}, "d": {"tested", Open, ""}})
	if len(k) != 3 || k["b"].Why != "a timer" || k["c"].Got != "bug" || k["d"].Got != "tested" {
		t.Errorf("updated: %v", k)
	}
	if err := os.WriteFile(file, []byte("a\tb\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if _, err := ReadKnown(file); err == nil {
		t.Error("a line with two fields is no error")
	}
}
