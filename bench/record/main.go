// Record writes a benchmark run's row to a table that keeps every earlier run: a row replaces only the one with its exact key.
//
//	record MACHINES.tsv TABLE.tsv COLUMN=VALUE...
//	record stored TABLE.tsv TO.tsv SINCE COLUMN=VALUE...
//
// The second finds a run that needn't be measured again: it copies the row with that key, if it was started after SINCE, and prints it
// as COLUMN=VALUE lines. It exits 3 if there is none.
//
// The table's first line names its columns, and those up to "run" are the key. The machine is filled in here: an id, which
// MACHINES.tsv explains.
package main

import (
	"bytes"
	"cmp"
	"crypto/sha256"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"regexp"
	"runtime"
	"slices"
	"strconv"
	"strings"
)

const machineHeader = "machine\tcpu\tcores\tthreads\tmemory_gib\tos"

func main() {
	stored := len(os.Args) > 5 && os.Args[1] == "stored"
	if len(os.Args) < 4 || !stored && os.Args[1] == "stored" {
		fmt.Fprintln(os.Stderr, "usage: record MACHINES.tsv TABLE.tsv COLUMN=VALUE...\n       record stored TABLE.tsv TO.tsv SINCE COLUMN=VALUE...")
		os.Exit(2)
	}
	spec, err := machine()
	switch {
	case err != nil:
	case stored:
		var fields []string
		if fields, err = copyStored(os.Args[2], os.Args[3], os.Args[4], os.Args[5:], spec); err == nil {
			if fields == nil {
				os.Exit(3)
			}
			fmt.Println(strings.Join(fields, "\n"))
		}
	default:
		err = record(os.Args[1], os.Args[2], os.Args[3:], spec)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "record:", err)
		os.Exit(1)
	}
}

// keyed is the row that fields give for a table with this header, and how many columns its key has.
func keyed(table string, header, fields []string, id string) (row []string, key int, err error) {
	if key = slices.Index(header, "run") + 1; key == 0 {
		return nil, 0, fmt.Errorf(`%s: no column "run", which ends the key`, table)
	}
	row = make([]string, len(header))
	given := make([]bool, len(header))
	for _, field := range append([]string{"machine=" + id}, fields...) {
		name, value, ok := strings.Cut(field, "=")
		i := slices.Index(header, name)
		switch {
		case !ok || i < 0:
			return nil, 0, fmt.Errorf("%s: no column for %q", table, field)
		case given[i]:
			return nil, 0, fmt.Errorf("%s: %q is given twice or filled in here", table, name)
		case strings.ContainsAny(value, "\t\n"):
			return nil, 0, fmt.Errorf("%s: a tab or a line's end in %q", table, field)
		}
		row[i], given[i] = value, true
	}
	if i := slices.Index(given[:key], false); i >= 0 {
		return nil, 0, fmt.Errorf("%s: the key's %q isn't given", table, header[i])
	}
	return row, key, nil
}

// copyStored copies the row with the key that fields give from table to another with its columns, if it was started after since, and
// returns it as COLUMN=VALUE; nil: there is none.
func copyStored(table, to, since string, fields, spec []string) ([]string, error) {
	header, rows, err := read(table)
	if err != nil {
		return nil, err
	}
	want, key, err := keyed(table, header, fields, machineID(spec))
	if err != nil {
		return nil, err
	}
	started := slices.Index(header, "started_sgt")
	if started < 0 {
		return nil, fmt.Errorf(`%s: no column "started_sgt"`, table)
	}
	at := slices.IndexFunc(rows, func(r []string) bool { return slices.Equal(r[:key], want[:key]) && r[started] > since })
	if at < 0 {
		return nil, nil
	}
	columns, others, err := read(to)
	if err != nil {
		return nil, err
	}
	if !slices.Equal(columns, header) {
		return nil, fmt.Errorf("%s has other columns than %s", to, table)
	}
	row := rows[at]
	if err := write(to, header, put(others, row, key)); err != nil {
		return nil, err
	}
	for i, name := range header {
		want[i] = name + "=" + row[i]
	}
	return want, nil
}

// record puts the row that fields give into the table, and the machine it ran on into machines.
func record(machines, table string, fields, spec []string) error {
	header, rows, err := read(table)
	if err != nil {
		return err
	}
	id := machineID(spec)
	row, key, err := keyed(table, header, fields, id)
	if err != nil {
		return err
	}

	machineColumns, known, err := read(machines)
	if errors.Is(err, fs.ErrNotExist) {
		machineColumns, err = strings.Split(machineHeader, "\t"), nil
	}
	if err != nil {
		return err
	}
	if got := strings.Join(machineColumns, "\t"); got != machineHeader {
		return fmt.Errorf("%s has the columns %q, not %q", machines, got, machineHeader)
	}
	if err := write(machines, machineColumns, put(known, append([]string{id}, spec...), 1)); err != nil {
		return err
	}
	return write(table, header, put(rows, row, key))
}

// put adds row in the order of the keys, the first key columns, in the place of the row with the same key if there is one.
func put(rows [][]string, row []string, key int) [][]string {
	rows = slices.DeleteFunc(rows, func(r []string) bool { return slices.Equal(r[:key], row[:key]) })
	rows = append(rows, row)
	slices.SortStableFunc(rows, func(a, b []string) int { return slices.CompareFunc(a[:key], b[:key], natural) })
	return rows
}

func read(table string) (header []string, rows [][]string, err error) {
	data, err := os.ReadFile(table)
	if err != nil {
		return nil, nil, err
	}
	for i, line := range strings.Split(strings.TrimSuffix(string(data), "\n"), "\n") {
		row := strings.Split(line, "\t")
		if i == 0 {
			header = row
			continue
		}
		if len(row) != len(header) {
			return nil, nil, fmt.Errorf("%s:%d: %d columns, not %d", table, i+1, len(row), len(header))
		}
		rows = append(rows, row)
	}
	return header, rows, nil
}

// write replaces the table in one step, so that a run stopped meanwhile leaves the old one.
func write(table string, header []string, rows [][]string) error {
	var b bytes.Buffer
	for _, row := range append([][]string{header}, rows...) {
		b.WriteString(strings.Join(row, "\t") + "\n")
	}
	if old, err := os.ReadFile(table); err == nil && bytes.Equal(old, b.Bytes()) {
		return nil
	}
	next := table + ".new"
	if err := os.WriteFile(next, b.Bytes(), 0o644); err != nil {
		return err
	}
	return os.Rename(next, table)
}

var parts = regexp.MustCompile(`\d+|\D+`)

// natural compares numbers in a and b as numbers: 0.3.3 is before 0.10.0.
func natural(a, b string) int {
	return cmp.Or(slices.CompareFunc(parts.FindAllString(a, -1), parts.FindAllString(b, -1), func(x, y string) int {
		m, errM := strconv.ParseUint(x, 10, 64)
		n, errN := strconv.ParseUint(y, 10, 64)
		if errM == nil && errN == nil {
			return cmp.Compare(m, n)
		}
		return strings.Compare(x, y)
	}), strings.Compare(a, b))
}

var cpuModel = regexp.MustCompile(`[\w-]*\d{3}\w*`)

// machineID is the same for the same spec on any computer, so tables from two never mix their machines up.
func machineID(spec []string) string {
	name := strings.ToLower(cpuModel.FindString(spec[0]))
	return fmt.Sprintf("%s-%.2x", cmp.Or(name, "cpu"), sha256.Sum256([]byte(strings.Join(spec, "\t"))))
}

// machine is what machineHeader names after the id.
func machine() ([]string, error) {
	var text [3]string
	for i, file := range []string{"/proc/cpuinfo", "/proc/meminfo", "/etc/os-release"} {
		data, err := os.ReadFile(file)
		if err != nil {
			return nil, err
		}
		text[i] = string(data)
	}
	return describe(text[0], text[1], text[2]), nil
}

func describe(cpuinfo, meminfo, release string) []string {
	cpu, threads, cores := runtime.GOARCH, 0, map[string]bool{}
	socket := ""
	for line := range strings.Lines(cpuinfo) {
		name, value, _ := strings.Cut(line, ":")
		value = strings.TrimSpace(value)
		switch strings.TrimSpace(name) {
		case "processor":
			threads++
		case "model name":
			cpu = value
		case "physical id":
			socket = value
		case "core id":
			cores[socket+" "+value] = true
		}
	}
	count := ""
	if len(cores) > 0 {
		count = strconv.Itoa(len(cores))
	}
	kib, _ := strconv.Atoi(first(meminfo, `(?m)^MemTotal:\s+(\d+)`))
	return []string{cpu, count, strconv.Itoa(threads), strconv.Itoa((kib + 1<<19) >> 20),
		first(release, `(?m)^PRETTY_NAME="?([^"\n]*)`)}
}

func first(text, pattern string) string {
	if m := regexp.MustCompile(pattern).FindStringSubmatch(text); m != nil {
		return m[1]
	}
	return ""
}
