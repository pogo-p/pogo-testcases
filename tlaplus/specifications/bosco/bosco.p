// bosco.tla as P: Bosco, one-step consensus with Byzantine faults (Song and van Renesse). A Proc machine is a correct
// process: it sends its vote to everyone, and with votes from N - T processes decides on more than (N + 3T) / 2 equal
// ones, else calls the underlying consensus: with the value more than (N - T) / 2 voted for, or its own if both have
// that many. TLA's pc: V0 and V1 are Start, S0 and S1 Voted (Ready once it heard from N - T), D0 and D1 Decided, U0 and
// U1 Calling; choice is the 0 or 1 decided or called with. TLA's rcvd is zeros and ones, its rcvd01 heard.
// atLeastNT(s) is |s| >= N - T, oneStep(s) |s| > (N + 3T) / 2 and majority(s) |s| > (N - T) / 2, for any N > 3T.
// A step after the votes are in is the process's own, so it may hear more first, as in TLA. With neither value at
// more than (N - T) / 2, it waits for another vote, as in TLA (and for ever if N - T is even and none comes).
// P differs: a Byz machine, a faulty process, sends each process up to two votes, all that can count: either, or both.

enum tValue { ZERO, ONE }

event eVote: (from: machine, v: tValue);
event eChoose;                          // a process's own step, once it heard from N - T
event eDecided: (p: Proc, v: tValue);   // told to specs
event eCalling: (p: Proc, v: tValue);

pure procs(): set[machine]; // every process, faulty ones too
pure correct(): set[machine];
pure proposal(p: Proc): tValue;
pure atLeastNT(s: set[machine]): bool;
pure oneStep(s: set[machine]): bool;
pure majority(s: set[machine]): bool;
pure fast(): bool; // N > 7T
pure within(s: set[machine], r: set[machine]): bool = forall (m: machine) :: m in s ==> m in r;
init-condition forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
init-condition forall (m: machine) :: m in correct() == m is Proc;
init-condition forall (s: set[machine], r: set[machine]) :: within(s, r) && atLeastNT(s) ==> atLeastNT(r);
init-condition forall (s: set[machine], r: set[machine]) :: within(s, r) && oneStep(s) ==> oneStep(r);
init-condition forall (s: set[machine], r: set[machine]) :: within(s, r) && majority(s) ==> majority(r);
init-condition forall (s: set[machine]) :: oneStep(s) ==> majority(s);
// together they are more than N + T, so they share more than T processes, a correct one
init-condition forall (s: set[machine], r: set[machine]) ::
    oneStep(s) && majority(r) ==> exists (p: Proc) :: p in s && p in r;
// N - T processes less the T faulty ones are more than (N + 3T) / 2, if N > 7T
init-condition forall (s: set[machine], r: set[machine]) ::
    fast() && atLeastNT(s) && (forall (p: Proc) :: p in s ==> p in r) ==> oneStep(r);
// for progress, as N > 3T
init-condition atLeastNT(correct()) && oneStep(procs());
init-condition forall (s: set[machine]) :: atLeastNT(s) ==> majority(s);

machine Proc {
    var heard: set[machine];
    var zeros: set[machine];
    var ones: set[machine];
    var choice: tValue;

    start state Start { // UponV0, UponV1
        defer eVote;
        entry {
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eVote;
                invariant forall new (e: eVote) :: e.from == this && e.v == proposal(this);
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                send p, eVote, (from = this, v = proposal(this));
            }
            goto Voted;
        }
    }
    state Voted {
        on eVote do (m: (from: machine, v: tValue)) {
            Hear(m);
            if (atLeastNT(heard)) {
                send this, eChoose;
                goto Ready;
            }
        }
    }
    state Ready {
        on eVote do (m: (from: machine, v: tValue)) { Hear(m); }
        on eChoose do {
            if (oneStep(zeros)) { // UponOneStep0
                Decide(ZERO);
            } else if (oneStep(ones)) { // UponOneStep1
                Decide(ONE);
            } else if (majority(zeros) && majority(ones)) { // UponUnderlyingUndecided
                Call(proposal(this));
            } else if (majority(zeros)) { // UponUnderlying0
                Call(ZERO);
            } else if (majority(ones)) { // UponUnderlying1
                Call(ONE);
            }
            goto Voted;
        }
    }
    state Decided { ignore eVote; }
    state Calling { ignore eVote; }

    fun Hear(m: (from: machine, v: tValue)) {
        heard += (m.from);
        if (m.v == ZERO) {
            zeros += (m.from);
        } else {
            ones += (m.from);
        }
    }
    fun Decide(v: tValue) {
        choice = v;
        announce eDecided, (p = this, v = v);
        goto Decided;
    }
    fun Call(v: tValue) {
        choice = v;
        announce eCalling, (p = this, v = v);
        goto Calling;
    }
}
init-condition forall (p: Proc) :: p.heard == default(set[machine]) && p.zeros == default(set[machine]) &&
    p.ones == default(set[machine]);

machine Byz {
    start state Lying {
        entry {
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eVote;
                invariant forall new (e: eVote) :: e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                Lie(p);
                Lie(p);
            }
        }
        ignore eVote;
    }
    fun Lie(p: machine) {
        if ($) {
            send p, eVote, (from = this, v = ZERO);
        } else if ($) {
            send p, eVote, (from = this, v = ONE);
        }
    }
}

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
    invariant nt_grows: forall (s: set[machine], r: set[machine]) :: within(s, r) && atLeastNT(s) ==> atLeastNT(r);
    invariant one_step_majority: forall (s: set[machine]) :: oneStep(s) ==> majority(s);
    invariant one_step_meets: forall (s: set[machine], r: set[machine]) ::
        oneStep(s) && majority(r) ==> exists (p: Proc) :: p in s && p in r;
    invariant fast_one_step: forall (s: set[machine], r: set[machine]) ::
        fast() && atLeastNT(s) && (forall (p: Proc) :: p in s ==> p in r) ==> oneStep(r);
    invariant vote_to: forall (e: eVote, m: machine) :: sent e && e targets m ==> m in procs();
    invariant choose_to: forall (e: eChoose, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant choose_ready: forall (e: eChoose, p: Proc) :: inflight e && e targets p ==> p is Ready;
    invariant choose_once: forall (e: eChoose, f: eChoose, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
}
// TypeOK: P's typing, and that votes in sent and rcvd are by processes, a correct one's its proposal
Theorem TypeOK {
    invariant vote_from: forall (e: eVote) :: sent e ==> e.from in procs();
    invariant vote_real: forall (e: eVote, p: Proc) :: sent e && e.from == p ==> e.v == proposal(p);
    invariant zeros_real: forall (p: Proc, q: Proc) :: q in p.zeros ==> proposal(q) == ZERO;
    invariant ones_real: forall (p: Proc, q: Proc) :: q in p.ones ==> proposal(q) == ONE;
    invariant heard_split: forall (p: Proc, m: machine) :: m in p.heard == (m in p.zeros || m in p.ones);
    invariant heard_procs: forall (p: Proc, m: machine) :: m in p.heard ==> m in procs();
}
// What a choice was made on
Lemma choices {
    invariant ready: forall (p: Proc) :: p is Ready ==> atLeastNT(p.heard);
    invariant decided0: forall (p: Proc) :: p is Decided && p.choice == ZERO ==> oneStep(p.zeros);
    invariant decided1: forall (p: Proc) :: p is Decided && p.choice == ONE ==> oneStep(p.ones);
    invariant called0: forall (p: Proc) :: p is Calling && p.choice == ZERO ==> majority(p.zeros);
    invariant called1: forall (p: Proc) :: p is Calling && p.choice == ONE ==> majority(p.ones);
}
// Lemma3_0 and Lemma3_1: no two processes decide differently in one step
Theorem Lemma3 {
    invariant lemma3: forall (p: Proc, q: Proc) :: p is Decided && q is Decided ==> p.choice == q.choice;
}
// Lemma4_0 and Lemma4_1: once one decides, the others call the underlying consensus only with its value
Theorem Lemma4 {
    invariant lemma4: forall (p: Proc, q: Proc) :: p is Decided && q is Calling ==> p.choice == q.choice;
}
// OneStep0 and OneStep1, which bosco.tla states but no model checks, as they need N > 7T: if every correct process
// proposes the same, they all decide it in one step
Theorem OneStep {
    invariant one_step0: fast() && (forall (p: Proc) :: proposal(p) == ZERO) ==>
        forall (p: Proc) :: !(p is Calling) && (p is Decided ==> p.choice == ZERO);
    invariant one_step1: fast() && (forall (p: Proc) :: proposal(p) == ONE) ==>
        forall (p: Proc) :: !(p is Calling) && (p is Decided ==> p.choice == ONE);
}

// bosco.cfg: INVARIANTS TypeOK Lemma3_0 Lemma3_1 Lemma4_0 Lemma4_1, for N = 4, T = F = 1; here any
Proof bosco_cfg {
    prove system;
    prove TypeOK using system;
    prove choices using system, TypeOK;
    prove Lemma3, Lemma4, OneStep using system, TypeOK, choices;
}

// APbosco.cfg (Apalache): the same invariants
Proof APbosco_cfg {
    prove system;
    prove TypeOK using system;
    prove choices using system, TypeOK;
    prove Lemma3, Lemma4 using system, TypeOK, choices;
}
