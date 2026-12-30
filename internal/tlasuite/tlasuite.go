// Package tlasuite is the suite of `pogo verify` and `pogo check` on the P translations of TLA+ specs, in tlaplus/: what
// TLC and TLAPS say of a spec is true of its translation.
package tlasuite

import (
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
	"github.com/pogo-p/pogo-testcases/internal/psuite"
)

const specs = "tlaplus/specifications"

var (
	proofBlock = regexp.MustCompile(`(?m)^Proof (\w+) \{`)
	skipped    = regexp.MustCompile(`(?m)^// (\S+): not translated`)
	specBlock  = regexp.MustCompile(`(?m)^\s*spec (\w+)`)
	unreached  = regexp.MustCompile(`(?m)^// not reached: ([^(\n]*[^(\s])`)
	stuck      = regexp.MustCompile(`(?m)^// check:.* expect=liveness\b`)
)

// Cases are, for each translation, its proofs (<folder>/<spec>.p) and its test world (<folder>/PTst/<spec>.p). A world with
// expect=liveness translates the model of its name, <spec>.cfg, which must fail there.
func Cases(root string) ([]cases.Case, error) {
	manifests, err := filepath.Glob(filepath.Join(root, filepath.FromSlash(specs), "*", "manifest.json"))
	if err != nil {
		return nil, err
	}
	var out []cases.Case
	for _, m := range manifests {
		some, err := folder(filepath.Dir(m))
		if err != nil {
			return nil, fmt.Errorf("%s: %w", filepath.Base(filepath.Dir(m)), err)
		}
		out = append(out, some...)
	}
	return out, nil
}

func folder(dir string) ([]cases.Case, error) {
	want, err := results(dir)
	if err != nil {
		return nil, err
	}
	files, err := filepath.Glob(filepath.Join(dir, "*.p"))
	if err != nil || len(files) == 0 { // not translated
		return nil, err
	}
	var out []cases.Case
	covered := map[string]bool{}
	for _, file := range files {
		b, err := os.ReadFile(file) //nolint:gosec // a case
		if err != nil {
			return nil, err
		}
		src, id := string(b), specs+"/"+filepath.Base(dir)+"/"+filepath.Base(file)
		for _, check := range namesIn(skipped, src) {
			covered[check] = true
		}
		about := psuite.TopicsOf(src)
		if blocks := namesIn(proofBlock, src); len(blocks) > 0 {
			pr := proofs{file: file, want: map[string]string{}}
			for _, name := range blocks {
				check, listed := checkOf(name, want)
				switch {
				case !listed:
					pr.want[name] = success
				case want[check] == "":
					return nil, fmt.Errorf("%s: proof %s: the manifest has no %s", filepath.Base(file), name, check)
				default:
					pr.want[name], covered[check] = want[check], true
				}
			}
			if pr.set, err = verifySettings(src); err != nil {
				return nil, fmt.Errorf("%s: %w", id, err)
			}
			out = append(out, cases.Case{ID: id, Topics: append([]string{"proofs"}, about...), Run: pr.run, Cores: solvers, Long: true})
		}
		world := filepath.Join(dir, "PTst", filepath.Base(file))
		b, err = os.ReadFile(world) //nolint:gosec // a case
		if os.IsNotExist(err) {
			continue
		} else if err != nil {
			return nil, err
		}
		w := check{files: []string{file, world}, unreached: namesIn(unreached, string(b)), monitors: namesIn(specBlock, src+"\n"+string(b))}
		slices.Sort(w.unreached)
		if w.stuck = stuck.Match(b); w.stuck {
			model := strings.TrimSuffix(filepath.Base(file), ".p") + ".cfg"
			if want[model] != failure {
				return nil, fmt.Errorf("%s: expect=liveness: the manifest has no failure of %s", world, model)
			}
			covered[model] = true
		}
		if w.set, err = checkSettings(string(b)); err != nil {
			return nil, fmt.Errorf("%s: %w", world, err)
		}
		out = append(out, cases.Case{ID: specs + "/" + filepath.Base(dir) + "/PTst/" + filepath.Base(file), Topics: append([]string{"programs"}, about...), Run: w.run, Long: true})
	}
	for _, check := range slices.Sorted(maps.Keys(want)) {
		if !covered[check] {
			return nil, fmt.Errorf("%s is neither translated nor said why not", check)
		}
	}
	return out, nil
}

// namesIn are the names that pattern's group finds in src.
func namesIn(pattern *regexp.Regexp, src string) []string {
	var out []string
	for _, m := range pattern.FindAllStringSubmatch(src, -1) {
		out = append(out, m[1])
	}
	return out
}

// checkOf is the manifest's check that a proof block translates: X_cfg is model X.cfg; Y_proof is the TLAPS module
// Y_proof.tla, or Y.tla if the theorems are in the spec itself. A leading _ is dropped, as no P name starts with a digit.
func checkOf(name string, want map[string]string) (string, bool) {
	name = strings.TrimPrefix(name, "_")
	if s, ok := strings.CutSuffix(name, "_cfg"); ok {
		return s + ".cfg", true
	}
	if s, ok := strings.CutSuffix(name, "_proof"); ok {
		if want[name+".tla"] != "" {
			return name + ".tla", true
		}
		return s + ".tla", true
	}
	return "", false
}

// results are the checks that dir's manifest lists: TLC's result of each model, and success for each TLAPS module.
func results(dir string) (map[string]string, error) {
	b, err := os.ReadFile(filepath.Join(dir, "manifest.json")) //nolint:gosec // a case
	if err != nil {
		return nil, err
	}
	var m struct {
		Modules []struct {
			Path   string
			Models []struct{ Path, Result string }
			Proof  *struct{}
		}
	}
	if err := json.Unmarshal(b, &m); err != nil {
		return nil, err
	}
	var paths []string
	for _, mod := range m.Modules {
		for _, model := range mod.Models {
			paths = append(paths, model.Path)
		}
	}
	depth := map[string]int{}
	for _, p := range paths {
		for slices.ContainsFunc(paths, func(q string) bool { return q != p && modelName(q, depth[p]) == modelName(p, depth[p]) }) {
			depth[p]++
		}
	}
	want := map[string]string{}
	for _, mod := range m.Modules {
		for _, model := range mod.Models {
			result := model.Result
			if result == "liveness failure" { // the manifest's name for any broken PROPERTY, [][A]_v too
				result = failure
			}
			want[modelName(model.Path, depth[model.Path])] = result
		}
		if mod.Proof != nil {
			want[filepath.Base(mod.Path)] = success
		}
	}
	return want, nil
}

// modelName is a model's file with depth folders above it: toolbox models are all MC.cfg, so Model_1_MC.cfg.
func modelName(path string, depth int) string {
	parts := strings.Split(filepath.ToSlash(path), "/")
	parts = parts[max(0, len(parts)-1-depth):]
	for i := range parts {
		parts[i] = strings.ReplaceAll(strings.TrimSuffix(parts[i], ".toolbox"), "-", "_")
	}
	return strings.Join(parts, "_")
}
