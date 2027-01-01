# pogo-testcases

The functional tests of [pogo](https://github.com/pogo-p/pogo): programs whose true result is known, and a runner that gives them to
a pogo binary and compares. pogo's own repository has the unit tests.

```sh
go run . run -pogo <pogo>                     # every case but the long ones, the proofs and the TLA+ specs
go run . run -pogo <pogo> -long               # every case
go run . run -pogo <pogo> gen/small/loops     # one folder, or one case
go run . run -pogo <pogo> -topic loops,flags  # what has one of these topics, in every suite
go run . run -pogo <pogo> -every 20           # a sample
go run . topics                               # the topics, and how many cases each has
go run . list -topic timers                   # the cases of a topic
```

Each case ends as

- **right**: pogo's verdict is what is true;
- **open**: pogo can't tell, or isn't sure (`possible BUG`, `tested, not proven`);
- **wrong**: it proves what doesn't hold, or reports a bug that isn't there;
- **broken**: it gives no verdict.

Any but the right ones must be in the list that `-known` names, with what pogo says and, for a wrong or a broken one, why. The run
fails if a case isn't as the list has it, a better one included. The list goes with a version of pogo, so pogo's repository keeps it
(`testdata/known-failures.tsv`). `-update` writes it again and keeps the reasons. `-out <folder>` keeps what pogo wrote for each case.

## gen: Go programs that are told to stop

The suite of `pogo gen`. The first line of each `main.go` says what the program really does once it gets its signals:

```go
// want: hangs, on TERM HUP
```

| | |
|---|---|
| `exits`, `hangs`, `crashes` | how it ends; an end that takes an hour's timer or a file that never comes is `hangs` |
| `loses work` | after `exits`: main returns while a goroutine still has a call to make. pogo's test `Workers` finds that |
| `rarely` | not in every run: goroutines must take turns in a certain way, or something must come from outside |
| `on TERM HUP` | the signals, one after the other; without it, TERM |

- `gen/small/<topic>/<case>/main.go`: one-screen programs, one Go pattern each. One named `ok_` exits, one named `bad_` doesn't, or
  loses work. Many come in pairs that differ in one thing, such as a channel with room for one value less.
- `gen/services/<name>/`: small services, each its own module. `publisher` only feeds the ones that use NATS.

pogo has to agree with itself too: `pogo check -x` of the P program that `pogo gen` wrote must find a bug where gen does.

`truth` runs the programs for real, several times each, to check what their first lines say. It needs `sh`, and gives each program 5
seconds after its last signal and 4 GB:

```sh
go run . truth gen/small/timers
go run . truth -nats <nats-server> gen/services
```

## p: P's regression tests and tutorials

The suite of `pogo check`, from [P's repository](p/README.md). Each program is checked with 300 random schedules and then exhaustively
(`-x`, up to 2,000 schedules). A program with a bug is right if both the random search finds it and the exhaustive one doesn't prove
the opposite; one that must be refused is right if pogo exits with 3.

P's verification tutorials are for `pogo verify`: what it can't prove must be exactly what doesn't hold (`p/proofs.tsv`). They are long cases.

## check: P programs that say how each test ends

A suite of `pogo check`: `check/small/<topic>/<case>.p`, one-screen programs, one thing each, mostly what pogo adds to P or prints itself:
tests with parameters, hot states, choices, scenarios, `pure` functions, limits, and the steps of a bug. One named `bad_` has a test with a
bug, or is refused; the tests of one named `ok_` have none. The first lines say what each test ends in:

```p
// want: count___n_2: proven
// want: count___n_3: BUG assertion failed: 3 is too many
// says: count___n_3: M(1) chooses 2
```

| | |
|---|---|
| `// want: <test>: <verdict>` | `BUG` and a part of its message, `proven`, `within limits`, or `tested` if the search can't end. Each test of the file needs one |
| `// says: <test>: <text>` | what else pogo must print about the test, or write in its trace. Only what every run with the bug has |
| `// check: max-steps=50` | settings that the program needs |
| `// refused: <text>` | the program has an error, which pogo must name |
| `// rare` | random schedules may miss the bugs |

Each program runs four times, and each must say the same: every schedule with two workers and with one, random ones, and random ones with
priorities (`check.pct`), which may miss a bug.

## verify: P programs with failing lines marked

A suite of `pogo verify`: `verify/small/<topic>/<case>.p`, one-screen programs, one thing each. One named `ok_` can't fail, one named
`bad_` can. The end of a line says what is true of it, and a line without a mark holds:

```p
assert n > 5; // fails
```

| | |
|---|---|
| `// fails` | some run fails there: no proof may say otherwise, and a search must have a confirmed trace to it |
| `// unproved` | it holds, but a proof would need an invariant that the program doesn't have |
| `// endless` | a loop that never ends |

Each program runs three times, and each must say the same: a proof with its search, the explicit search alone, and the solver's search
alone. A line `// verify: machines=2 depth=3` gives the settings that a program needs.

## tlaplus: TLA+ specs in P

The suite of `pogo verify`, and of `pogo check` on bigger programs: 58 folders of tlaplus/Examples with [translations](tlaplus/README.md). TLC's and
TLAPS's results, from each folder's `manifest.json`, are what is true of them. All are long cases, so name them:

```sh
go run . run -pogo <pogo> tlaplus/specifications/ewd840
```

## veil: Veil's examples

Not a suite: the Lean examples that `mise run bench-veil` in pogo's repository proves beside pogo ([which](veil/README.md)).

## bench: pogo beside other tools

Not a suite: the scripts that time pogo and other tools on the programs here, with their results. pogo's repository has a `mise run` command for
each, which installs the tools it needs; [run them yourself](https://github.com/pogo-p/pogo/blob/main/docs/run-benchmarks.md) says how.

| Folder | What | Command |
|---|---|---|
| `bench/p` | P, on its tutorials in `p/` | `bench-p` |
| `bench/tla` | TLAPS, TLC and tlx, on the specs in `tlaplus/` | `bench-tla` |
| `bench/search` | TLC and tlx, on five protocols written in P and TLA+ with the same steps | `bench-tla-same`, `bench-tla-poll` |
| `bench/veil` | Veil, on the examples in `veil/` and three of the protocols in `bench/search` | `bench-veil` |

The `.tsv` files keep every run. The columns up to `run` are the key: program, tool, version, settings, machine. A run replaces only rows with
its own key, and one that the table has isn't measured again unless its program or spec has changed
([what is kept](https://github.com/pogo-p/pogo/blob/main/docs/run-benchmarks.md#which-rows-are-kept)). `bench/record` writes them, and
`bench/machines.tsv` says what each machine is.

## A new Go case

Add its folder; there is no list to update. The folder's name is its first topic, the others follow from what the code calls. A new topic
goes into `topics.tsv`. Then run `truth` and `run` on it.

## Licence

MIT, see [LICENSE](LICENSE). P's files in `p/` and the specs in `tlaplus/` have their own ([p](p/LICENSE.txt), [tlaplus](tlaplus/LICENSE.md)), MIT too
unless a file says otherwise. Veil's in `veil/` are under [Apache 2.0](veil/LICENSE).
