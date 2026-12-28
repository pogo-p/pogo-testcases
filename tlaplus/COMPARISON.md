# TLA+ (TLC, TLAPS) vs pogo on tlaplus/Examples

**pogo gives upstream's result on 237 of 255 checks.** The other 18 aren't translated, one of them because of a
limit of pogo's.

- **Stronger:** `pogo verify` proves the translation for any size, so most of the 237 are stronger results than TLC's.
- **Weaker:** `verify` proves no liveness, and on one check pogo can't reach TLC's failure
  ([below](#pogos-limit)).
- **Speed:** measured in [pogo's docs](https://github.com/pogo-p/pogo/blob/main/docs/benchmarks-tla.md).

## The checks

The 58 folders' manifests list 255 checks: TLC models (`.cfg`) and TLAPS modules (`.tla`). Each is translated to P and
checked by pogo, or has a line saying why not.

| Outcome | Checks |
|---|---|
| Translated, pogo gives upstream's result (proved, or the failure's trace) | 237 |
| Not translated: repeats another check | 10 |
| Not translated: TLC tooling with no property (animations, statistics, smoke runs, log matching) | 7 |
| Not translated: pogo's limit | 1 |

## Where they differ

| | TLC and TLAPS | pogo |
|---|---|---|
| Size | TLC checks one finite model (3 nodes, `MaxNat = 5`) | `verify` proves any size |
| Effort | TLAPS proofs are written step by step | you name inductive invariants and cvc5 does the steps; [some need more help](https://github.com/pogo-p/pogo/blob/main/docs/internals/verify.md#when-cvc5-needs-help) |
| Atomicity | an action reads and writes any variables at once | a step handles one message, so reading another process takes a request and answer, and traces grow |
| Liveness | TLC checks temporal properties under WF/SF fairness | only `check`, in bounded worlds: hot states, by fair random schedules or `--exhaustive` |

## pogo's limit

### MCDistributedReplicatedLog: no liveness lasso over unbounded state

Upstream's result is a liveness failure of `InSync` (the logs are equal again and again).

- TLC finds it only because `VIEW DropCommonPrefix` hashes states without the prefix all logs share.
- pogo proves TypeOK and BoundedLag and checks AllExtending, but InSync's failure isn't reached.
- Random schedules sync the logs within a few steps. The run that never does has probability about 2^-k over k copies.
- `--exhaustive` needs a repeated state, but logs only grow. It stops at `check.max-steps` or the memory limit.

Missing: a view for fingerprints (replaying cycles, since a view can fake one), or liveness in `verify`.

## Smaller issues

- LockHS.p: `q == pc` needs an invariant ruling out keys other than 1 and 2. `--probe` names the fact.
- MisraReachability's Reachable.p: P has no set union, so it's a pure function without a body. It needs a no-null init
  condition and, for the proof, set extensionality.
