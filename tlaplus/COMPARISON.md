# TLA+ (TLC, TLAPS) vs pogo on tlaplus/Examples

**pogo gives upstream's result on 238 of 255 checks.** The other 17 repeat another check or have no property to check.

- **Stronger:** `pogo verify` proves the translation for any size, so most of the 238 are stronger results than TLC's.
- **Weaker:** `verify` proves no liveness. Where the state grows for ever, `check` finds a liveness failure only in a model
  that leaves out what grows ([below](#a-state-that-only-grows)).
- **Speed:** measured in [pogo's docs](https://github.com/pogo-p/pogo/blob/main/docs/benchmarks-tla.md).

## The checks

The 58 folders' manifests list 255 checks: TLC models (`.cfg`) and TLAPS modules (`.tla`). Each is translated to P and
checked by pogo, or has a line saying why not.

| Outcome | Checks |
|---|---|
| Translated, pogo gives upstream's result (proved, or the failure's trace) | 238 |
| Not translated: repeats another check | 10 |
| Not translated: TLC tooling with no property (animations, statistics, smoke runs, log matching) | 7 |

## Where they differ

| | TLC and TLAPS | pogo |
|---|---|---|
| Size | TLC checks one finite model (3 nodes, `MaxNat = 5`) | `verify` proves any size |
| Effort | TLAPS proofs are written step by step | you name inductive invariants and cvc5 does the steps; [some need more help](https://github.com/pogo-p/pogo/blob/main/docs/internals/verify.md#when-cvc5-needs-help) |
| Atomicity | an action reads and writes any variables at once | a step handles one message, so reading another process takes a request and answer, and traces grow |
| Liveness | TLC checks temporal properties under WF/SF fairness | only `check`, in bounded worlds: hot states, by fair random schedules or `--exhaustive` |

## A state that only grows

Upstream's result for `MCDistributedReplicatedLog` is a liveness failure of `InSync` (each two logs are equal again and
again). To find it a search has to come back to a state, but the logs only grow.

| | How the state repeats |
|---|---|
| TLC | `VIEW DropCommonPrefix`: states that differ only in the prefix all logs share count as one. TLC takes the view at its word, and a wrong one can show a cycle that isn't there |
| pogo | [the model](specifications/FiniteMonotonic/MCDistributedReplicatedLog.p) itself keeps only how far each log is past the shortest. `pogo verify` proves, for any number of servers, that each run of it is one of the whole logs, as fair as TLA+ asks, and `pogo check -x` finds the cycle |

## Smaller issues

- LockHS.p: `q == pc` needs an invariant ruling out keys other than 1 and 2. `--probe` names the fact.
- MisraReachability's Reachable.p: P has no set union, so it's a pure function without a body. It needs a no-null init
  condition and, for the proof, set extensionality.
