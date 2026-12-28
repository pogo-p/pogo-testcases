// TCommit.tla as P: what transaction commit must achieve, with no word on how. TLA's RMs read each other's state:
// canCommit and notCommitted look at all of rmState at once. Here an RM asks the Registry, which knows what every RM
// did and grants or refuses a move in one atomic step; an RM's rmState is its P state. P differs: a granted move
// reaches the RM's state when it hears of it. TwoPhase.p and PaxosCommit.p do without the Registry.

enum tMove { PREPARE, COMMIT, ABORT }

event eMove: (rm: RM, move: tMove); // may I?
event eMoved: (move: tMove);
event eRefused;

pure registry(): Registry;
pure rms(): set[machine];
init-condition registry() is Registry;
init-condition forall (m: machine) :: m in rms() == m is RM;

machine Registry {
    var prepared: set[machine]; // the RMs prepared or committed
    var committed: bool;        // some RM is committed

    start state Serving {
        on eMove do (m: (rm: RM, move: tMove)) {
            if (m.move == PREPARE) {
                prepared += (m.rm);
            } else if (m.move == COMMIT && prepared == rms()) { // canCommit
                committed = true;
            } else if (m.move == ABORT && !committed) { // notCommitted
                prepared -= (m.rm);
            } else {
                send m.rm, eRefused;
                return;
            }
            send m.rm, eMoved, (move = m.move,);
        }
    }
}
init-condition forall (r: Registry) :: !r.committed && r.prepared == default(set[machine]);

machine RM {
    start state Start {
        entry {
            if ($) {
                send registry(), eMove, (rm = this, move = PREPARE);
            } else {
                send registry(), eMove, (rm = this, move = ABORT);
            }
            goto Working;
        }
    }
    state Working {
        on eMoved do (m: (move: tMove)) {
            if (m.move == PREPARE) {
                Decide();
                goto Prepared;
            }
            goto Aborted;
        }
        // never refused: no RM commits before this one prepares
    }
    state Prepared {
        on eMoved do (m: (move: tMove)) {
            if (m.move == COMMIT) {
                goto Committed;
            }
            goto Aborted;
        }
        on eRefused do { Decide(); }
    }
    state Committed { }
    state Aborted { }

    fun Decide() {
        if ($) {
            send registry(), eMove, (rm = this, move = COMMIT);
        } else {
            send registry(), eMove, (rm = this, move = ABORT);
        }
    }
}

Lemma system {
    invariant registry_is: registry() is Registry;
    invariant all_rms: forall (m: machine) :: m in rms() == m is RM;
    invariant move_to: forall (e: eMove, m: machine) :: sent e ==> e.rm is RM && (e targets m ==> m == registry());
    invariant answer_to: forall (e: event, m: machine) :: sent e && e targets m && (e is eMoved || e is eRefused) ==> m is RM;
}
// An RM has one request or one answer on its way at most, one its state waits for
Lemma one_at_a_time {
    invariant asking: forall (e: eMove) :: inflight e ==>
        (e.rm is Working && e.move != COMMIT) || (e.rm is Prepared && e.move != PREPARE);
    invariant moved: forall (e: eMoved, r: RM) :: inflight e && e targets r ==>
        (r is Working && e.move != COMMIT) || (r is Prepared && e.move != PREPARE);
    invariant refused: forall (e: eRefused, r: RM) :: inflight e && e targets r ==> !(r is Start);
    invariant one_move: forall (e: eMove, f: eMove) :: inflight e && inflight f && e.rm == f.rm ==> e == f;
    invariant one_answer: forall (e: event, f: event, r: RM) :: inflight e && inflight f && e targets r && f targets r &&
        (e is eMoved || e is eRefused) && (f is eMoved || f is eRefused) ==> e == f;
    invariant not_both: forall (e: eMove, f: event) :: inflight e && inflight f && (f is eMoved || f is eRefused) ==>
        !(f targets e.rm);
}
// The registry knows first: an RM's state, and the answer on its way to it, are what the registry granted
Lemma granted {
    invariant prepared: forall (r: RM, g: Registry) :: g == registry() && (r is Prepared || r is Committed) ==>
        r in g.prepared || exists (e: eMoved) :: inflight e && e targets r && e.move == ABORT;
    invariant preparing: forall (r: RM, g: Registry, e: eMoved) :: g == registry() && inflight e && e targets r &&
        e.move == PREPARE ==> r in g.prepared;
    invariant refused: forall (r: RM, e: eRefused) :: inflight e && e targets r ==> r is Prepared;
    invariant aborted: forall (r: RM, g: Registry) :: g == registry() && r is Aborted ==> !(r in g.prepared);
    invariant aborting: forall (r: RM, g: Registry, e: eMoved) :: g == registry() && inflight e && e targets r &&
        e.move == ABORT ==> !(r in g.prepared);
    invariant committed: forall (r: RM, g: Registry) :: g == registry() && r is Committed ==> g.committed;
    invariant committing: forall (g: Registry, e: eMoved) :: g == registry() && inflight e && e.move == COMMIT ==> g.committed;
    invariant all_prepared: forall (r: RM, g: Registry) :: g == registry() && g.committed ==> r in g.prepared;
    invariant working: forall (r: RM, g: Registry) :: g == registry() && (r is Start || r is Working) && r in g.prepared ==>
        exists (e: eMoved) :: inflight e && e targets r && e.move == PREPARE;
}
Theorem TCConsistent {
    invariant consistent: forall (r1: RM, r2: RM) :: !(r1 is Aborted && r2 is Committed);
}

// TCommit.cfg: INVARIANTS TCTypeOK TCConsistent for 3 RMs; here any number. TCTypeOK is P's typing.
Proof TCommit_cfg {
    prove system;
    prove one_at_a_time using system;
    prove granted using system, one_at_a_time;
    prove TCConsistent using system, granted;
}

// APTCommit.cfg (Apalache): the same invariants.
Proof APTCommit_cfg {
    prove system;
    prove one_at_a_time using system;
    prove granted using system, one_at_a_time;
    prove TCConsistent using system, granted;
}

// TCommit_proof.tla: THEOREM TCorrect == TCSpec => []Inv, the same two.
Proof TCommit_proof {
    prove system;
    prove one_at_a_time using system;
    prove granted using system, one_at_a_time;
    prove TCConsistent using system, granted;
}
