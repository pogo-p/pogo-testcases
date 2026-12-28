// c1cs.tla as P: consensus in one communication step with crashes (Brasileiro et al., Figure 1). A Proc machine sends
// its value to everyone and waits for N - T proposals: all equal, it decides and says so to everyone; else it adopts a
// value it has N - 2T proposals of, if any, and calls the underlying consensus. Told of a decision, it decides too.
// TLA's pc: PROPOSE is Start, DECIDE Waiting (Ready once it has N - T proposals), CALL Calling, DONE Done, CRASH
// Crashed; v is v, dValue is decision once decided, rcvdMsg is heard (who proposed) and votes (who proposed what).
// atLeastNT(s) is |s| >= N - T and atLeastN2T(s) |s| >= N - 2T, for any N > 3T. Core_T1 is the process's own step once
// it has N - T proposals, so it may hear more first, as in TLA.
// P differs: a process proposes before it hears anything; of two values with N - 2T proposals (CHOOSE) it adopts the
// last to get there; and processes do crash, up to F of them, where TLA's Crash waits for fewer than F live ones.

event eProposed: (from: Proc, v: int);
event eDecision: (from: Proc, v: int);
event eCore;                         // a process's own step, once it has N - T proposals
event eCrash;                        // a faulty process's crash
event eDecided: (p: Proc, v: int);   // told to specs
event eCalling: (p: Proc, v: int);

pure procs(): set[machine]; // every process, faulty ones too
pure proposal(p: Proc): int;
pure faulty(p: Proc): bool; // may crash: at most F <= T of them
pure atLeastNT(s: set[Proc]): bool;
pure atLeastN2T(s: set[Proc]): bool;
pure within(s: set[Proc], r: set[Proc]): bool = forall (p: Proc) :: p in s ==> p in r;
init-condition forall (m: machine) :: m in procs() == m is Proc;
init-condition forall (s: set[Proc], r: set[Proc]) :: within(s, r) && atLeastNT(s) ==> atLeastNT(r);
init-condition forall (s: set[Proc], r: set[Proc]) :: within(s, r) && atLeastN2T(s) ==> atLeastN2T(r);
init-condition forall (s: set[Proc]) :: atLeastNT(s) ==> atLeastN2T(s);
// N > 3T: N - T processes and N - 2T share one
init-condition forall (s: set[Proc], r: set[Proc]) ::
    atLeastNT(s) && atLeastN2T(r) ==> exists (p: Proc) :: p in s && p in r;
// two sets of N - T share N - 2T
init-condition forall (s: set[Proc], r: set[Proc], both: set[Proc]) ::
    atLeastNT(s) && atLeastNT(r) && (forall (p: Proc) :: p in s && p in r ==> p in both) ==> atLeastN2T(both);
// for progress: the correct processes are N - T
init-condition forall (s: set[Proc]) :: (forall (p: Proc) :: !faulty(p) ==> p in s) ==> atLeastNT(s);

machine Proc {
    var v: int;
    var heard: set[Proc];
    var votes: map[int, set[Proc]];
    var first: int;    // the first value heard, and whether another one was
    var mixed: bool;
    var led: bool;     // whether some value has N - 2T proposals: leader does
    var leader: int;
    var decided: bool;
    var decision: int;

    start state Start { // Propose
        defer eProposed, eDecision;
        entry {
            var p: machine;
            v = proposal(this);
            foreach (p in procs())
                invariant forall new (e: event) :: e is eProposed;
                invariant forall new (e: eProposed) :: e.from == this && e.v == proposal(this);
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                send p, eProposed, (from = this, v = v);
            }
            if (faulty(this) && $) {
                send this, eCrash;
            }
            goto Waiting;
        }
    }
    state Waiting {
        on eProposed do (m: (from: Proc, v: int)) {
            Hear(m);
            if (atLeastNT(heard)) {
                send this, eCore;
                goto Ready;
            }
        }
        on eDecision do (m: (from: Proc, v: int)) { Decide(m.v); } // T2
        on eCrash do { Crash(); }
    }
    state Ready {
        on eProposed do (m: (from: Proc, v: int)) { Hear(m); }
        on eCore do { // Core_T1
            if (!mixed) {
                Decide(first);
            }
            if (led) {
                v = leader;
            }
            announce eCalling, (p = this, v = v);
            goto Calling;
        }
        on eDecision do (m: (from: Proc, v: int)) { Decide(m.v); }
        on eCrash do { Crash(); }
    }
    state Calling {
        ignore eProposed;
        on eDecision do (m: (from: Proc, v: int)) { Decide(m.v); }
        on eCrash do { Crash(); }
    }
    state Done {
        ignore eProposed, eDecision, eCore;
        on eCrash do { Crash(); }
    }
    state Crashed { ignore eProposed, eDecision, eCore; }

    fun Hear(m: (from: Proc, v: int)) {
        if (heard == default(set[Proc])) {
            first = m.v;
        } else if (m.v != first) {
            mixed = true;
        }
        heard += (m.from);
        if (!(m.v in votes)) {
            votes[m.v] = default(set[Proc]);
        }
        votes[m.v] += (m.from);
        if (atLeastN2T(votes[m.v])) {
            led = true;
            leader = m.v;
        }
    }
    fun Decide(x: int) {
        var p: machine;
        decided = true;
        decision = x;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eDecision;
            invariant forall new (e: eDecision) :: e.from == this && e.v == x;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
        {
            send p, eDecision, (from = this, v = x);
        }
        announce eDecided, (p = this, v = x);
        goto Done;
    }
    fun Crash() { // now or later
        if ($$) {
            goto Crashed;
        }
        send this, eCrash;
    }
}
init-condition forall (p: Proc) :: p.heard == default(set[Proc]) && p.votes == default(map[int, set[Proc]]) &&
    !p.mixed && !p.led && !p.decided;

// q proposed x to p
pure voted(p: Proc, x: int, q: Proc): bool = x in p.votes && q in p.votes[x];
// for the proof: the processes that propose what p does, and whether N - T propose x, one of them having sent it
pure alike(p: Proc): set[Proc];
init-condition forall (p: Proc, q: Proc) :: q in alike(p) == (proposal(q) == proposal(p));
pure backed(x: int): bool = exists (p: Proc) :: !(p is Start) && proposal(p) == x && atLeastNT(alike(p));

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant nt_grows: forall (s: set[Proc], r: set[Proc]) :: within(s, r) && atLeastNT(s) ==> atLeastNT(r);
    invariant n2t_grows: forall (s: set[Proc], r: set[Proc]) :: within(s, r) && atLeastN2T(s) ==> atLeastN2T(r);
    invariant nt_is_n2t: forall (s: set[Proc]) :: atLeastNT(s) ==> atLeastN2T(s);
    invariant nt_meets_n2t: forall (s: set[Proc], r: set[Proc]) ::
        atLeastNT(s) && atLeastN2T(r) ==> exists (p: Proc) :: p in s && p in r;
    invariant nt_share_n2t: forall (s: set[Proc], r: set[Proc], both: set[Proc]) ::
        atLeastNT(s) && atLeastNT(r) && (forall (p: Proc) :: p in s && p in r ==> p in both) ==> atLeastN2T(both);
    invariant proposing: forall (p: Proc, q: Proc) :: q in alike(p) == (proposal(q) == proposal(p));
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eProposed || e is eDecision || e is eCore || e is eCrash) ==> m is Proc;
    invariant proposal_from: forall (e: eProposed) :: sent e ==> e.from is Proc;
    invariant decision_from: forall (e: eDecision) :: sent e ==> e.from is Proc;
    invariant crash_faulty: forall (e: eCrash, p: Proc) :: sent e && e targets p ==> faulty(p);
    invariant core_once: forall (e: eCore, f: eCore, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant core_to: forall (e: eCore, p: Proc) :: inflight e && e targets p ==>
        p is Ready || p is Done || p is Crashed;
}
// What a process heard: votes sorts heard by value, first is all of it unless mixed, and leader has N - 2T votes if
// any value does
Lemma hearing {
    invariant proposed: forall (e: eProposed) :: sent e ==> e.v == proposal(e.from) && !(e.from is Start);
    invariant sorted: forall (p: Proc, x: int, q: Proc) :: voted(p, x, q) == (q in p.heard && proposal(q) == x);
    invariant proposers: forall (p: Proc, q: Proc) :: q in p.heard ==> !(q is Start);
    invariant unmixed: forall (p: Proc, q: Proc) :: q in p.heard && !p.mixed ==> proposal(q) == p.first;
    invariant leads: forall (p: Proc) :: p.led ==> p.leader in p.votes && atLeastN2T(p.votes[p.leader]);
    invariant none_leads: forall (p: Proc, x: int) :: !p.led && x in p.votes ==> !atLeastN2T(p.votes[x]);
    invariant enough: forall (p: Proc) :: p is Ready || p is Calling ==> atLeastNT(p.heard);
    invariant unanimous: forall (p: Proc) :: p is Ready && !p.mixed ==>
        p.first in p.votes && atLeastNT(p.votes[p.first]);
}
// Who heard N - T proposals has N - 2T of any value that N - T processes proposed, and no other value has as many
Lemma seen {
    invariant one_backed: forall (x: int, y: int) :: backed(x) && backed(y) ==> x == y;
    invariant heard_backed: forall (p: Proc, x: int) :: x in p.votes && atLeastNT(p.votes[x]) ==> backed(x);
    invariant seen_any: forall (p: Proc, q: Proc) :: atLeastNT(p.heard) && atLeastNT(alike(q)) ==>
        proposal(q) in p.votes;
}
Lemma seen_enough {
    invariant seen_n2t: forall (p: Proc, q: Proc) :: atLeastNT(p.heard) && atLeastNT(alike(q)) ==>
        atLeastN2T(p.votes[proposal(q)]);
}
Lemma leading {
    invariant seen_leads: forall (p: Proc, x: int) :: atLeastNT(p.heard) && backed(x) ==> p.led;
    invariant only_leader: forall (p: Proc, x: int) :: p.led && backed(x) ==> p.leader == x;
}

// IndStrengthens, conjunct by conjunct; the rest of it is above (a message received was sent, none before PROPOSE)
Theorem IndStrengthens {
    invariant crashes: forall (p: Proc) :: p is Crashed ==> faulty(p);
    invariant own_value: forall (p: Proc) :: p is Waiting || p is Ready ==> p.v == proposal(p);
    invariant decision_sent: forall (e: eDecision) :: sent e ==> e.from.decided && e.from.decision == e.v;
    invariant decisions_agree: forall (e: eDecision, f: eDecision) :: sent e && sent f ==> e.v == f.v;
    invariant decision_backed: forall (e: eDecision) :: sent e ==> backed(e.v);
    invariant decided_backed: forall (p: Proc) :: p.decided ==> backed(p.decision);
    invariant done_decided: forall (p: Proc) :: p is Done ==> p.decided;
    invariant decided_late: forall (p: Proc) :: p.decided ==> p is Done || p is Crashed;
}
// A process whose value isn't its proposal any more adopted one with N - 2T proposals; calling, it adopts if it can
Theorem Adopted {
    invariant adopted: forall (p: Proc) :: !(p is Start) && p.v != proposal(p) ==>
        p.v in p.votes && atLeastN2T(p.votes[p.v]);
    invariant calling: forall (p: Proc) :: p is Calling && p.led ==> p.v == p.leader;
    // who proposed a value N - T propose keeps it
    invariant keeps: forall (p: Proc) :: !(p is Start) && atLeastNT(alike(p)) ==> p.v == proposal(p);
}
// Validity: a decision is some process's value; beyond it, some process proposed it
Theorem Validity {
    invariant validity: forall (p: Proc) :: p.decided ==> exists (q: Proc) :: !(q is Start) && q.v == p.decision;
    invariant proposed: forall (p: Proc) :: p.decided ==> exists (q: Proc) :: proposal(q) == p.decision;
}
// WeakAgreement: no two processes decide differently, crashed ones included. Agreement: and whoever calls the
// underlying consensus does so with the value decided
Theorem Agreement {
    invariant agree: forall (p: Proc, q: Proc) :: p.decided && q.decided ==> p.decision == q.decision;
    invariant call_agrees: forall (p: Proc, q: Proc) :: p is Calling && q.decided ==> p.v == q.decision;
}

// c1cs.cfg: INVARIANTS TypeOK Validity Agreement WeakAgreement IndStrengthens, for N = 4, T = F = 1 and two values;
// here any (TLC has no result upstream). TypeOK is P's typing. Not proved: PROPERTY Termination (<>); PTst/c1cs.p
// checks it.
Proof c1cs_cfg {
    prove system;
    prove hearing using system;
    prove seen using system, hearing;
    prove seen_enough using system, hearing, seen;
    prove leading using system, hearing, seen, seen_enough;
    prove IndStrengthens, Adopted using system, hearing, seen, leading;
    prove Validity, Agreement using system, hearing, seen, leading, IndStrengthens, Adopted;
}

// APc1cs.cfg (Apalache): INVARIANTS TypeOK Validity Agreement WeakAgreement
Proof APc1cs_cfg {
    prove system;
    prove hearing using system;
    prove seen using system, hearing;
    prove seen_enough using system, hearing, seen;
    prove leading using system, hearing, seen, seen_enough;
    prove IndStrengthens, Adopted using system, hearing, seen, leading;
    prove Validity, Agreement using system, hearing, seen, leading, IndStrengthens, Adopted;
}
