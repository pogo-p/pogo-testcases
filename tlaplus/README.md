# tlaplus

Verbatim copies of specification folders from https://github.com/tlaplus/Examples at
e49bb98b42b19f73a9b9f449e6b6563a44156406 (MIT, see LICENSE.md, unless a file says otherwise), with P translations
beside them. Only the `.p` files are pogo's; the rest is never edited.
[How pogo compares with TLC and TLAPS](COMPARISON.md).

## How results map

Each folder's `.p` files translate the checks its `manifest.json` lists:

| Upstream | In P |
|---|---|
| TLC model `X.cfg` | proof `X_cfg`, which must give the manifest's result |
| TLAPS module `Y.tla` | proof `Y_proof` (`Y` if already so named), which must prove |
| TLC model `X.cfg`, failing its liveness | world `PTst/X.p` with `expect=liveness`, which must fail so too |
| a check P can't express | a line `// X.cfg: not translated: why` |

A safety failure comes with a trace. Where TLC has no result ("unknown"), pogo must reach one. A "liveness failure" of a
property that a proof translates is a step's, as refinement is, so a safety failure.

## Running it

```sh
go run . run -pogo <pogo> tlaplus                           # every spec, long; a folder or a file runs alone too
go run . run -pogo <pogo> tlaplus/specifications/ewd840
```

A translation is two cases: `<folder>/<spec>.p`, its proofs with `pogo verify`, and `<folder>/PTst/<spec>.p`, its test world
with `pogo check`, which must find no bug and reach every state and handler. Lines in a file change how it runs:

- `// verify: depth=N machines=M timeout=S ...` in a spec, `// check: schedules=N max-steps=N exhaustive ...` in a world;
- `expect=liveness` on that `// check:` line: every test of the world must have a cycle that breaks its liveness, and no other bug;
- `// not reached: State on e do (why)` in a world: a handler that no test reaches.

`mise run bench-tla` in pogo's repository compares time and memory with TLAPS, TLC and tlx. [bench/tla/results.tsv](../bench/tla/results.tsv)
has a row per run, with the engine's version and limits, and
[pogo's docs](https://github.com/pogo-p/pogo/blob/main/docs/benchmarks-tla.md) what they show. Read the rows with this in mind:

- A `pogo` row is `pogo verify` on a whole `.p` file, often several models and proofs, for any size. A `tlaps` row is one
  proof module, also for any size. A `tlc` or `tlx` row is one model at one size.
- A `check` row is `pogo check -x` on the file's tests, stopped after 5 s each: it shows the search's speed. Its
  worlds are often not the models' sizes, so don't compare its time or states with a `tlc` row's.
- `steps left open`: upstream's TLAPS proof has steps without a proof.
- TLC's memory follows its Java heap (6 GB at most), not only what it needs.
- Memory is sampled every 20 ms, so a run shorter than about 0.1 s can show too little, even 0.

## Writing translations

See [TRANSLATING.md](TRANSLATING.md). The reference is `specifications/chang_roberts/ChangRoberts.p`.

- A proof name can't start with a digit, so it may start with `_` (`_2PCwithBTM_cfg`).
- Models sharing a file name are named by enough folders to be unique, without `.toolbox`: `Model_1/MC.cfg` is
  `Model_1_MC.cfg`.
- `// verify: depth=N machines=M search-timeout=S` widens the counterexample search (S seconds per check);
  `strategy=search` skips the proof of a model that fails.
- What a translation leaves out (liveness, for one) is said beside its proof.

## Folders left out

Puzzles and sequential algorithms: no parties that talk to each other, so a P program of one would be a single machine
stepping through its own state.

| Folders | What they are |
|---|---|
| CarTalkPuzzle, DieHard, EinsteinRiddle, MissionariesAndCannibals, Moving_Cat_Puzzle, N-Queens, SlidingPuzzles, Stones, tower_of_hanoi | puzzles, solved by searching one state |
| LeastCircularSubstring, LoopInvariance, Majority, TransitiveClosure, braf, btree | sequential algorithms and data structures |
| CoffeeCan, GameOfLife, KnuthYao, glowingRaccoon | a process on one global state (beans, a grid, a coin, molecule counts) |
| LearnProofs, TLC, sums_even | exercises for TLAPS and TLC |
| PaxosHowToWinATuringAward | the lecture's Consensus, Voting and Paxos, the specs in Paxos laid out differently; `Paxos/Paxos.p` proves its Inv for any ballots, so MCPaxosSmall and MCPaxosTiny too |
