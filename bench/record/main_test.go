package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

var spec = []string{"AMD Ryzen 9 9950X3D 16-Core Processor", "16", "32", "31", "Arch Linux"}

const header = "protocol\ttool\tversion\tsettings\tmachine\trun\tresult\twall_s\n"

func newTable(t *testing.T) string {
	t.Helper()
	table := filepath.Join(t.TempDir(), "same.tsv")
	if err := os.WriteFile(table, []byte(header), 0o644); err != nil {
		t.Fatal(err)
	}
	return table
}

func machinesOf(table string) string { return filepath.Join(filepath.Dir(table), "machines.tsv") }

func add(t *testing.T, table string, spec []string, fields ...string) {
	t.Helper()
	if err := record(machinesOf(table), table, fields, spec); err != nil {
		t.Fatal(err)
	}
}

func lines(t *testing.T, file string) []string {
	t.Helper()
	data, err := os.ReadFile(file)
	if err != nil {
		t.Fatal(err)
	}
	return strings.Split(strings.TrimSuffix(string(data), "\n"), "\n")[1:]
}

func lock(version, run, seconds string) []string {
	return []string{"protocol=Lock", "tool=tlx", "version=" + version, "settings=workers=8 limit=1800", "run=" + run, "result=pass", "wall_s=" + seconds}
}

func TestOnlyTheSameKeyIsReplaced(t *testing.T) {
	table, id := newTable(t), machineID(spec)
	add(t, table, spec, lock("0.10.0", "1", "3")...)
	add(t, table, spec, lock("0.3.3", "10", "2")...)
	add(t, table, spec, lock("0.3.3", "2", "2")...)
	add(t, table, spec, lock("0.2.1", "1", "9")...)
	add(t, table, spec, lock("0.3.3", "2", "1.5")...) // measured again
	row := func(version, run, seconds string) string {
		return strings.Join([]string{"Lock", "tlx", version, "workers=8 limit=1800", id, run, "pass", seconds}, "\t")
	}
	want := []string{row("0.2.1", "1", "9"), row("0.3.3", "2", "1.5"), row("0.3.3", "10", "2"), row("0.10.0", "1", "3")}
	if got := lines(t, table); !slices.Equal(got, want) {
		t.Errorf("got\n%s\nwant\n%s", strings.Join(got, "\n"), strings.Join(want, "\n"))
	}
}

func TestSettingsAndMachineArePartOfTheKey(t *testing.T) {
	table := newTable(t)
	add(t, table, spec, lock("0.3.3", "1", "2")...)
	other := lock("0.3.3", "1", "4")
	other[3] = "settings=workers=1 limit=1800"
	add(t, table, spec, other...)
	moreMemory := slices.Clone(spec)
	moreMemory[3] = "62"
	add(t, table, moreMemory, lock("0.3.3", "1", "3")...)
	if got := lines(t, table); len(got) != 3 {
		t.Errorf("%d rows, not 3:\n%s", len(got), strings.Join(got, "\n"))
	}
	machines := lines(t, machinesOf(table))
	if len(machines) != 2 || machineID(spec) == machineID(moreMemory) {
		t.Errorf("the machines are\n%s", strings.Join(machines, "\n"))
	}
	if !slices.Contains(machines, machineID(spec)+"\t"+strings.Join(spec, "\t")) {
		t.Errorf("the first machine isn't in\n%s", strings.Join(machines, "\n"))
	}
}

func TestStored(t *testing.T) {
	const at = "2026-12-28 10:00:00"
	columns := strings.TrimSuffix(header, "\n") + "\tstarted_sgt\n"
	table, to := newTable(t), newTable(t)
	for _, file := range []string{table, to} {
		if err := os.WriteFile(file, []byte(columns), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	add(t, table, spec, append(lock("0.3.3", "1", "2"), "started_sgt="+at)...)
	key := lock("0.3.3", "1", "")[:5]
	otherSettings, otherSpec := slices.Clone(key), slices.Clone(spec)
	otherSettings[3], otherSpec[0] = "settings=workers=1", "Some CPU 1234X"
	for name, c := range map[string]struct {
		since     string
		key, spec []string
	}{
		"changed since":  {"2026-12-28 10:00:01", key, spec},
		"never":          {"9999", key, spec},
		"other version":  {"2026-12-27 09:00:00", lock("0.4.0", "1", "")[:5], spec},
		"other run":      {"2026-12-27 09:00:00", lock("0.3.3", "2", "")[:5], spec},
		"other settings": {"2026-12-27 09:00:00", otherSettings, spec},
		"other machine":  {"2026-12-27 09:00:00", key, otherSpec},
	} {
		if got, err := copyStored(table, to, c.since, c.key, c.spec); err != nil || got != nil {
			t.Errorf("%s: got %q, %v", name, got, err)
		}
	}
	if got := lines(t, to); len(got) != 0 {
		t.Errorf("copied %q", got)
	}
	got, err := copyStored(table, to, "2026-12-28 09:59:59", key, spec)
	if err != nil {
		t.Fatal(err)
	}
	for _, field := range []string{"result=pass", "wall_s=2", "started_sgt=" + at, "machine=" + machineID(spec)} {
		if !slices.Contains(got, field) {
			t.Errorf("no %s in %q", field, got)
		}
	}
	if !slices.Equal(lines(t, to), lines(t, table)) {
		t.Errorf("copied %q, not %q", lines(t, to), lines(t, table))
	}
}

func TestABadRowChangesNothing(t *testing.T) {
	table := newTable(t)
	add(t, table, spec, lock("0.3.3", "1", "2")...)
	before := lines(t, table)
	good := lock("0.3.3", "1", "7")
	for name, fields := range map[string][]string{
		"a column that isn't there": append(slices.Clone(good), "speed=3"),
		"no value":                  append(slices.Clone(good), "result"),
		"no version, a key column":  slices.Concat(good[:2], good[3:]),
		"a column twice":            append(slices.Clone(good), "result=pass"),
		"its own machine":           append(slices.Clone(good), "machine=mine"),
		"a tab":                     append(good[:5:5], "result=a\tb"),
	} {
		if err := record(machinesOf(table), table, fields, spec); err == nil {
			t.Errorf("%s: no error", name)
		}
		if got := lines(t, table); !slices.Equal(got, before) {
			t.Errorf("%s: the table is now\n%s", name, strings.Join(got, "\n"))
		}
	}
	known := lines(t, machinesOf(table))
	other := filepath.Join(t.TempDir(), "machines.tsv")
	if err := os.WriteFile(other, []byte(machineHeader+"\tkernel\n"+known[0]+"\t7.3\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := record(other, table, good, spec); err == nil || !slices.Equal(lines(t, table), before) || lines(t, other)[0] != known[0]+"\t7.3" {
		t.Errorf("machines with other columns: %v, and the tables are now\n%q\n%q", err, lines(t, table), lines(t, other))
	}
	if err := os.WriteFile(table, []byte("tool\tresult\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := record(machinesOf(table), table, []string{"tool=tlx"}, spec); err == nil {
		t.Error("a table without a key: no error")
	}
}

func TestDescribe(t *testing.T) {
	core := func(processor, socket, id string) string {
		return "processor\t: " + processor + "\nmodel name\t: Some CPU 1234X\nphysical id\t: " + socket + "\ncore id\t\t: " + id + "\n\n"
	}
	got := describe(core("0", "0", "0")+core("1", "0", "0")+core("2", "1", "0"), "MemTotal:       32386440 kB\nMemFree: 1 kB\n",
		"NAME=x\nPRETTY_NAME=\"Arch Linux\"\n")
	if want := []string{"Some CPU 1234X", "2", "3", "31", "Arch Linux"}; !slices.Equal(got, want) {
		t.Errorf("got %q, want %q", got, want)
	}
	if id := machineID(got); !strings.HasPrefix(id, "1234x-") {
		t.Errorf("the id is %s", id)
	}
}

// Every table in git must be one that record can add to, with no key twice.
func TestTablesInGit(t *testing.T) {
	columns, known, err := read("../machines.tsv")
	if err != nil {
		t.Fatal(err)
	}
	if got := strings.Join(columns, "\t"); got != machineHeader {
		t.Errorf("machines.tsv has the columns %q, not %q", got, machineHeader)
	}
	ids := map[string]bool{}
	for _, m := range known {
		ids[m[0]] = true
		if m[0] != machineID(m[1:]) {
			t.Errorf("machines.tsv: %s isn't the id of its row", m[0])
		}
	}
	for _, table := range []string{"p/results.tsv", "search/poll.tsv", "search/same.tsv", "tla/results.tsv", "veil/results.tsv"} {
		header, rows, err := read(filepath.Join("..", table))
		if err != nil {
			t.Error(err)
			continue
		}
		key, machine := slices.Index(header, "run")+1, slices.Index(header, "machine")
		if key == 0 || machine < 0 || machine >= key || len(rows) == 0 {
			t.Errorf("%s: no key, no machine in it, or no rows", table)
			continue
		}
		for i, row := range rows {
			if !ids[row[machine]] {
				t.Errorf("%s:%d: the machine %s isn't in machines.tsv", table, i+2, row[machine])
			}
			if i > 0 && slices.CompareFunc(rows[i-1][:key], row[:key], natural) >= 0 {
				t.Errorf("%s:%d: not after the row before it", table, i+2)
			}
		}
	}
}
