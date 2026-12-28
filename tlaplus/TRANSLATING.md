# Translating a TLA+ spec into idiomatic P

Read first: the spec's `.tla` and `.cfg`, its folder's `README.md`, and the references: `chang_roberts` (a ring),
`locks_auxiliary_vars` (shared memory, refinement), `bcastByz` (broadcast, thresholds, Byzantine faults),
`transaction_commit` (commit, Paxos per instance). P's own proofs in `p/Tutorial/Advanced`, and
their corrected copies in pogo's `testdata/pogo/verify`, show quorum protocols.

## The loop

1. `pogo lint <spec>.p`: parse, type check, and the warnings (a send no state takes, a state no goto reaches, a
   handler nothing sends to), each with the line to change. Milliseconds; fix all before going on.
2. `pogo check` on the tests.
3. `pogo verify --dev --probe`: short limits, and each unproved obligation gets a `hint:` naming the fact that proves
   it (json: `hint`). An unproved `choose(n)` names the bound to add.
4. `pogo verify` without `--dev` once clean: `--dev` shows a true but slow obligation as unknown.

Proofs may also write `m in h.cars` with `m: machine` against a `set[Car]` (pogo's, not P's), and `choose(keys(m))`
is a key of a map not equal to its default. Body-less pures may give a `set[int]` in check (subsets of `check.pure-ints`).

## The program, `<spec>.p`

- **A machine per role, an event per message type.** TLA's per-process arrays are machine variables; its `pc` and phase
  variables are P states. No machine holds the whole system's state, no `eStep`/`eNext` picks an action for it, no set of
  message records stands in for the network. If what you wrote has one machine, or a machine indexing maps by process id,
  start again. The exception (user, 2026-12-21): a spec that is no distributed program (the abstract spec a protocol
  refines, a sequential algorithm, a test of definitions) is one machine, its actions steps it sends itself.
- **What a process knows, it was told.** A TLA guard that reads another process's state becomes a message carrying it. If
  the spec means the read as atomic (a lock, a global condition), the state belongs to a machine of its own that serves
  one request per step: the lock, the bridge, a register per shared variable.
- **Shared memory**: a machine per variable, read and write events, an answer to each, writes too (messages arrive in any
  order). The process waits for the answer in a P state named for what it waits for.
- **Spontaneous steps** (a timeout, a crash, a fault, leaving a critical section) are events a machine sends itself
  (`send this, eTimeout;`) or `if ($)`. A Byzantine process is a machine that sends any message to anyone.
- **Constants are pure functions** without a body, with their ASSUMEs as `init-condition`s, restated as a proved `Lemma`
  (init conditions hold only at the start): `pure right(x: Node): Node;`, `pure isQuorum(s: set[machine]): bool;`. Any
  size, not the model's. Give their parameters the kind they are about (`p: Proc`, not `p: machine`): check gives them a
  value for every argument, and quantifiers over `machine` range over null.
- **Init conditions hold of P's default values** (0, false, the first enum element, the empty set), or check finds no world
  to run: number ballots from 1 so that 0 means none, rather than start a variable at -1.
- **Cardinalities** become predicates on sets with the facts the arithmetic gives (`N > 3T`: two quorums share a correct
  process; the correct ones are a quorum). State every fact the protocol uses, for progress too, so that check has no
  degenerate table, and say in a comment what each predicate is in the spec's terms.
- Send, then `goto` a state that waits; avoid entries that send (an invariant can't tell whether an entry has run), but for
  a `Start` state that always leaves.
- A fact that must outlast a decision gets a state or a variable: a leader that goes to `Chosen`, not a predicate over a
  set that messages still change.
- **Refinement** (`PROPERTY Other!Spec`): the abstract spec is a `spec` machine observing events the program announces, and
  asserts that each step is one it allows. Proofs can name a spec's variables, not its state: keep what they need in
  variables.
- No `assume` to make a proof pass, no `axiom` for what an init condition can say.

## The proof

- `Proof X_cfg` per model, `Proof Y_proof` per TLAPS module (naming: `README.md` here), proving at least what upstream
  checks there. TypeOK is mostly P's typing; if it is all upstream checks, also try the property the protocol is for
  (agreement, consistency, mutual exclusion) as a theorem of its own, and drop it only with a comment saying what stopped
  it.
- Structure: a lemma for the constants, one for routing (who sends what to whom), one for "one request at a time", then
  the protocol's reasons, then the property. Comment what each lemma means, not how the solver uses it.
- Start from upstream's inductive invariant (`*_proof.tla`, `Inv`) or the old translation's
  (in pogo's repository, `git show 03c06e2:testdata/tlaplus/specifications/<folder>/<file>.p`), restated over messages: `inflight`, `sent`,
  `targets`.
- A broadcast: a `foreach` over a set or map has `visited` in its invariants, the elements done so far (the whole set
  once the loop ends), and `old(x)`, x as the loop began. `forall new (e: eDone) :: forall (q: Node) :: e targets q ==>
  q in visited` says each node is sent one at most, with no hand-kept `told` set; `old(counter)` replaces a `before`
  copy above the loop.
- A program with a spec's asserts or a loop's invariants: try all lemmas in one `prove` command first. Each command proves
  those again with only its own premises, and the ones they don't follow from run to the timeout (Peterson: 32 s, then 2 s).
- Premises (`using`) are assumed before and after a step, but not in the middle of it: a loop's invariants and a spec's
  asserts see them only as of before. Where one step does too much, an invariant on its send loop is a cut: it is proved
  on entry, then assumed.
- `while` takes no invariants: loop over a set with `foreach`, or do one element a step with an event the machine sends
  itself. After a `foreach` over a set or map its invariants' `visited` is the whole collection.
- Say that a singleton is one (`forall (c: Counter) :: c == counter()`), and quantify over the machine rather than go
  through the pure function (`r.waiting`, not `resource().waiting`).
- Sizes: give the threshold predicates no body, say in init conditions what they are by `sizeof` (check then has one table)
  and, as another, what that gives (two of them meet); restate only the latter in the lemma.
- A threshold grows: if `s` is a quorum and `s` is within `r`, so is `r`. Say so where the protocol counts on it.
- The proof delivers messages in any order, a run keeps one sender's in order. A request sent before a crash can so arrive
  after later ones: tag requests with the life they are of (diskpaxos).
- Where TLA ends a phase in an action of its own, so should P (`eEndPhase`): the hard step then starts from facts already
  proved, not from the last answer.
- "Unknown" on steps that do matter is often too many premises, or one too few: write the step's argument by hand, then
  name only the invariants it uses (`using ready_free, routing_mine`). What follows from others in the same state goes in
  a lemma of its own, proved from them alone, so that the next step starts from it (diskpaxos's outlook and grounds).
- A lemma that is its own reason (an earlier proposal can't win, since a later one exists, since an earlier one...) is
  split: first why each event was sent, in terms of older events, then the claim.
- A model whose result is a safety failure needs a trace from the search: a `// verify: machines=N depth=N` line.
- `// X.cfg: not translated: <why>` only for what P can't say. Liveness isn't such: see below. `// X: not proved: <why>`
  only after a real attempt, with what was tried.

## The world, `PTst/<spec>.p`

A `Main` machine that creates TLC's world (small where TLC's is large) and a `test` per model, with `spec` machines for
upstream's liveness (a `hot` state until it happens) and any safety property events show. `TestCheckTLATranslations` runs it:
no bug, every state and handler reached. Constants are enumerated, so it covers every ring, quorum system or initial value.

- A handler no run reaches gets a `// not reached: <Machine.State on eX do> (why)` line. Spec machines and `defer`/`ignore`
  aren't counted: write those as `// not reached, not counted: ...` if worth saying. One only reordered messages reach
  stays unreached in check, which keeps each sender's order as P does: say `(only reordered messages reach it)`.
- Quorum systems multiply fast: 3 acceptors have 13, 4 have 123, 5 about 11,000. Past 3, sample them with `worlds=` on the `// check:` line.
- Safety goes into these specs too, as events show it: a mutation of the protocol should fail the check as well as the proof.
  Two learners, not one, where agreement is the point.
- The resting state of a liveness spec is `cold`: a plain state doesn't reset the count of steps spent `hot`.
- Where the `.tla` has WF or SF on what a random pick decides, the pick is fair: `$$`, or `choose(values, fair)`. Pick only
  from what the action is enabled for: a pick that a later guard rejects still counts as that value's turn.
- A run delivers one machine's messages to another in order. A crash a machine sends itself once comes before anything else:
  let its handler crash or send it again (`if ($)`).
- Index by machine rather than by int in conditions on pure functions without a body: in check a `forall` over ints takes
  only the world's `ints`, and an `exists` takes them all and may not end.
- If plain schedules miss a mutation the proof catches, try `pct=4` or `pos` on the `// check:` line.
- A pure function's argument can't be an enum in check: make it one function per value.
- A spec's start entry can't call a pure function without a body: the spec counts from the events it sees.
- A value code and proofs both use is one pure function with a body, not a `fun` copy: check evaluates it (unless its body
  quantifies or reads another machine).
- A spec watching events from two kinds of machine tells them apart with `x is Kind`, in a handler too: no event per kind.

## Before it is done

1. `pogo verify <spec>.p`: verified, or the failure upstream has, in seconds rather than minutes.
2. `pogo check --exhaustive --coverage <spec>.p PTst/<spec>.p` (with `--set check.max-steps=N` for protocols that loop, then `max-steps=N` on the `// check:` line), or sampled.
3. Break it: three or more mutations of the protocol (a dropped guard, a wrong recipient, a smaller quorum) each fail the
   proof, and those with a visible effect fail the check too. A mutation that still verifies means the proof is hollow.
4. The header, at most 15 lines: which machine is which TLA variable or process, and where the P program differs (events
   consumed once, guards restated as what was told, steps split or merged). Comments are 1-2 lines. Width 120.
