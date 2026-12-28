// cf1s_folklore.tla as P: one-step consensus with crashes (Dobre and Suri, Algorithm 2, lines 1-4). A Proc machine
// sends its proposal to everyone and waits for N - T votes: it decides on N - T equal ones, else calls the underlying
// consensus with its own proposal. TLA's pc: V0 and V1 are Start, S0 and S1 Voted (Ready once it has N - T votes), D0
// and D1 Decided, U0 and U1 Calling, BYZ Crashed; proposal(p) is the 0 or 1 in their names. TLA's nRcvd0 and nRcvd1
// are the sizes of zeros and ones. atLeastNT(s) is |s| >= N - T, for any N > 3T. Decide is the process's own step once
// it has N - T votes, so it may hear more first, as in TLA.
// P differs: a process that crashes before its vote is out leaves it with any of the others, where TLA adds one faulty
// vote anyone may receive; TLA's Faulty has a slip for V1 (nSnt0F' = nSnt1F + 1) that isn't kept, and a crashed 1
// may reach some processes as a crashed 0 does.

enum tValue { ZERO, ONE }

event eVote: (from: Proc, v: tValue);
event eDecide;                          // a process's own step, once it has N - T votes
event eCrash;                           // a faulty process's crash
event eDecided: (p: Proc, v: tValue);   // told to specs
event eCalling: (p: Proc);

pure procs(): set[machine]; // every process, faulty ones too
pure proposal(p: Proc): tValue;
pure faulty(p: Proc): bool; // may crash: at most F <= T of them
pure atLeastNT(s: set[machine]): bool;
init-condition forall (m: machine) :: m in procs() == m is Proc;
// N > 2T: two sets of N - T share a process
init-condition forall (s: set[machine], r: set[machine]) ::
    atLeastNT(s) && atLeastNT(r) ==> exists (p: Proc) :: p in s && p in r;
init-condition forall (s: set[machine], r: set[machine]) ::
    atLeastNT(s) && (forall (m: machine) :: m in s ==> m in r) ==> atLeastNT(r);
// for progress: the correct processes are N - T
init-condition forall (s: set[machine]) :: (forall (p: Proc) :: !faulty(p) ==> p in s) ==> atLeastNT(s);

machine Proc {
    var heard: set[machine];
    var zeros: set[machine];
    var ones: set[machine];
    var decision: tValue;

    start state Start { // Propose
        defer eVote;
        entry {
            if (faulty(this) && $) {
                Vote(true);
                goto Crashed;
            }
            Vote(false);
            if (faulty(this) && $) {
                send this, eCrash;
            }
            goto Voted;
        }
    }
    state Voted {
        on eVote do (m: (from: Proc, v: tValue)) {
            Hear(m);
            if (atLeastNT(heard)) {
                send this, eDecide;
                goto Ready;
            }
        }
        on eCrash do { Crash(); }
    }
    state Ready {
        on eVote do (m: (from: Proc, v: tValue)) { Hear(m); }
        on eDecide do {
            if (atLeastNT(zeros)) {
                Decide(ZERO);
            } else if (atLeastNT(ones)) {
                Decide(ONE);
            }
            announce eCalling, (p = this,);
            goto Calling;
        }
        on eCrash do { Crash(); }
    }
    state Decided {
        ignore eVote;
        on eCrash do { Crash(); }
    }
    state Calling {
        ignore eVote;
        on eCrash do { Crash(); }
    }
    state Crashed { ignore eVote, eDecide; }

    // partly: crashing on the way, the vote reaches any of the processes
    fun Vote(partly: bool) {
        var p: machine;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eVote;
            invariant forall new (e: eVote) :: e.from == this && e.v == proposal(this);
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
        {
            if (!partly || $) {
                send p, eVote, (from = this, v = proposal(this));
            }
        }
    }
    fun Hear(m: (from: Proc, v: tValue)) {
        heard += (m.from);
        if (m.v == ZERO) {
            zeros += (m.from);
        } else {
            ones += (m.from);
        }
    }
    fun Decide(v: tValue) {
        decision = v;
        announce eDecided, (p = this, v = v);
        goto Decided;
    }
    fun Crash() { // now or later
        if ($$) {
            goto Crashed;
        }
        send this, eCrash;
    }
}
init-condition forall (p: Proc) :: p.heard == default(set[machine]) && p.zeros == default(set[machine]) &&
    p.ones == default(set[machine]);

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant nt_meet: forall (s: set[machine], r: set[machine]) ::
        atLeastNT(s) && atLeastNT(r) ==> exists (p: Proc) :: p in s && p in r;
    invariant nt_grows: forall (s: set[machine], r: set[machine]) ::
        atLeastNT(s) && (forall (m: machine) :: m in s ==> m in r) ==> atLeastNT(r);
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eVote || e is eDecide || e is eCrash) ==> m is Proc;
    invariant from_procs: forall (e: eVote) :: sent e ==> e.from is Proc;
    invariant crash_faulty: forall (e: eCrash, p: Proc) :: sent e && e targets p ==> faulty(p);
    invariant decide_ready: forall (e: eDecide, p: Proc) :: inflight e && e targets p ==> p is Ready || p is Crashed;
    invariant one_decide: forall (e: eDecide, f: eDecide, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
}
// TypeOK: P's typing, and what its counters stand for: a vote is its sender's proposal, counted once; only faulty
// processes crash
Theorem TypeOK {
    invariant crashes: forall (p: Proc) :: p is Crashed ==> faulty(p);
    invariant vote_real: forall (e: eVote) :: sent e ==> e.v == proposal(e.from);
    invariant zeros_real: forall (p: Proc, q: Proc) :: q in p.zeros ==> proposal(q) == ZERO;
    invariant ones_real: forall (p: Proc, q: Proc) :: q in p.ones ==> proposal(q) == ONE;
    invariant heard_split: forall (p: Proc, m: machine) :: m in p.heard == (m in p.zeros || m in p.ones);
}
// OneStep0_Ltl: if every process proposes 0, none calls the underlying consensus or decides 1. OneStep1_Ltl, the same
// for 1, says only that it ends so (<>); here always.
Theorem OneStep {
    invariant ready: forall (p: Proc) :: p is Ready ==> atLeastNT(p.heard);
    invariant only_zeros: (forall (p: Proc) :: proposal(p) == ZERO) ==>
        forall (p: Proc) :: p.ones == default(set[machine]) && p.heard == p.zeros;
    invariant only_ones: (forall (p: Proc) :: proposal(p) == ONE) ==>
        forall (p: Proc) :: p.zeros == default(set[machine]) && p.heard == p.ones;
    invariant onestep0: (forall (p: Proc) :: proposal(p) == ZERO) ==>
        forall (p: Proc) :: !(p is Calling) && (p is Decided ==> p.decision == ZERO);
    invariant onestep1: (forall (p: Proc) :: proposal(p) == ONE) ==>
        forall (p: Proc) :: !(p is Calling) && (p is Decided ==> p.decision == ONE);
}
// Beyond upstream's checks: no two processes decide differently in one step, and a decision is on N - T votes for it
Theorem Agreement {
    invariant voted_zero: forall (p: Proc) :: p is Decided && p.decision == ZERO ==> atLeastNT(p.zeros);
    invariant voted_one: forall (p: Proc) :: p is Decided && p.decision == ONE ==> atLeastNT(p.ones);
    invariant agreement: forall (p: Proc, q: Proc) :: p is Decided && q is Decided ==> p.decision == q.decision;
}

// cf1s_folklore.cfg: INVARIANTS TypeOK, PROPERTIES OneStep0_Ltl OneStep1_Ltl, for N = 4, T = F = 1; here any
Proof cf1s_folklore_cfg {
    prove system;
    prove TypeOK using system;
    prove OneStep using system, TypeOK;
    prove Agreement using system, TypeOK;
}
