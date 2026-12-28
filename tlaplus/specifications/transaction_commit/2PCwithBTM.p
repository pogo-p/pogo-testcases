// 2PCwithBTM.tla as P: two-phase commit where RMs and the transaction manager may fail, and a backup (BTM) decides when
// the TM's decision is hidden. In PlusCal they share rmState and tmState; those are the Board's, which serves one
// request per step: an RM's move (Prepare, Decide, Fail), a manager's await (canCommit or canAbort) and its write of
// tmState. The Board keeps what those guards read: who is prepared, who aborted, whether any committed or failed. A
// manager's pc is its P state: TS/BTS Asking, TC/TA/BTC/BTA Telling, F1/F2 Hiding. P differs: a refused RM asks again
// and a manager told WAIT asks again, where TLA's await isn't enabled.

enum tMove { PREPARE, COMMIT, ABORT, FAIL }
enum tTM { INIT, COMMITTED, ABORTED, HIDDEN }
enum tVerdict { MAY_COMMIT, MAY_ABORT, WAIT }

event eMove: (rm: RM, move: tMove);
event eMoved: (move: tMove);
event eRefused;
event eAsk: (from: Manager);
event eVerdict: (verdict: tVerdict);
event eTell: (from: Manager, tm: tTM);
event eTold;

pure board(): Board;
pure rms(): set[machine];
pure backup(m: Manager): bool;
pure rmMayFail(): bool;
pure tmMayFail(): bool;
init-condition board() is Board;
init-condition forall (m: machine) :: m in rms() == m is RM;
init-condition forall (m: Manager, n: Manager) :: backup(m) == backup(n) ==> m == n; // one TM, one BTM

machine Board {
    var tm: tTM;
    var prepared: set[machine]; // rmState = "prepared"
    var aborted: set[machine];  // rmState = "aborted"
    var committed: bool;        // some rmState = "committed"
    var failed: bool;           // some rmState = "failed"

    start state Serving {
        on eMove do (m: (rm: RM, move: tMove)) {
            if (m.move == PREPARE) {
                prepared += (m.rm);
            } else if (m.move == COMMIT && tm == COMMITTED) {
                prepared -= (m.rm);
                committed = true;
            } else if (m.move == ABORT && (!(m.rm in prepared) || tm == ABORTED)) {
                prepared -= (m.rm);
                aborted += (m.rm);
            } else if (m.move == FAIL && rmMayFail() && !failed) {
                prepared -= (m.rm);
                failed = true;
            } else {
                send m.rm, eRefused;
                return;
            }
            send m.rm, eMoved, (move = m.move,);
        }
        on eAsk do (m: (from: Manager)) {
            var v: tVerdict;
            v = WAIT;
            if (tm == HIDDEN || !backup(m.from)) {
                if (prepared == rms() || committed) { // canCommit
                    v = MAY_COMMIT;
                } else if (failed || sizeof(aborted) > 0) { // canAbort
                    v = MAY_ABORT;
                }
            }
            send m.from, eVerdict, (verdict = v,);
        }
        on eTell do (m: (from: Manager, tm: tTM)) {
            tm = m.tm;
            send m.from, eTold;
        }
    }
}
init-condition forall (b: Board) :: b.tm == INIT && !b.committed && !b.failed &&
    b.prepared == default(set[machine]) && b.aborted == default(set[machine]);

machine RM {
    start state Start {
        entry {
            Move(PREPARE);
            goto Working;
        }
    }
    state Working {
        on eMoved do (m: (move: tMove)) {
            if (m.move == PREPARE) {
                Move(COMMIT);
                goto Prepared;
            }
            End(m.move);
        }
        on eRefused do { Move(PREPARE); }
    }
    state Prepared {
        on eMoved do (m: (move: tMove)) { End(m.move); }
        on eRefused do { Move(COMMIT); }
    }
    state Committed { }
    state Aborted { }
    state Failed { }

    // next is how it goes on when all is well; it may abort or fail instead
    fun Move(next: tMove) {
        if ($) {
            send board(), eMove, (rm = this, move = next);
        } else if ($) {
            send board(), eMove, (rm = this, move = ABORT);
        } else {
            send board(), eMove, (rm = this, move = FAIL);
        }
    }
    fun End(move: tMove) {
        if (move == COMMIT) {
            goto Committed;
        } else if (move == ABORT) {
            goto Aborted;
        }
        goto Failed;
    }
}

// TM, and the backup BTM
machine Manager {
    start state Start {
        entry {
            send board(), eAsk, (from = this,);
            goto Asking;
        }
    }
    state Asking {
        on eVerdict do (m: (verdict: tVerdict)) {
            if (m.verdict == WAIT) {
                send board(), eAsk, (from = this,);
                return;
            }
            if (m.verdict == MAY_COMMIT) {
                send board(), eTell, (from = this, tm = COMMITTED);
            } else {
                send board(), eTell, (from = this, tm = ABORTED);
            }
            goto Telling;
        }
    }
    state Telling {
        on eTold do {
            if (!backup(this) && tmMayFail()) {
                send board(), eTell, (from = this, tm = HIDDEN);
                goto Hiding;
            }
            goto Done;
        }
    }
    state Hiding {
        on eTold goto Done;
    }
    state Done { }
}

Lemma system {
    invariant board_is: board() is Board;
    invariant all_rms: forall (m: machine) :: m in rms() == m is RM;
    invariant managers: forall (m: Manager, n: Manager) :: backup(m) == backup(n) ==> m == n;
    invariant move_to: forall (e: eMove, m: machine) :: sent e ==> e.rm is RM && (e targets m ==> m == board());
    invariant ask_to: forall (e: eAsk, m: machine) :: sent e ==> e.from is Manager && (e targets m ==> m == board());
    invariant tell_to: forall (e: eTell, m: machine) :: sent e ==> e.from is Manager && (e targets m ==> m == board());
    invariant to_rm: forall (e: event, m: machine) :: sent e && e targets m && (e is eMoved || e is eRefused) ==> m is RM;
    invariant to_manager: forall (e: event, m: machine) :: sent e && e targets m && (e is eVerdict || e is eTold) ==> m is Manager;
}
// An RM, and a manager, has one request or one answer on its way at most, one its state waits for
Lemma one_at_a_time {
    invariant moving: forall (e: eMove) :: inflight e ==>
        (e.rm is Working && e.move != COMMIT) || (e.rm is Prepared && e.move != PREPARE);
    invariant moved: forall (e: eMoved, r: RM) :: inflight e && e targets r ==>
        (r is Working && e.move != COMMIT) || (r is Prepared && e.move != PREPARE);
    invariant refused: forall (e: eRefused, r: RM) :: inflight e && e targets r ==> r is Working || r is Prepared;
    invariant one_move: forall (e: eMove, f: eMove) :: inflight e && inflight f && e.rm == f.rm ==> e == f;
    invariant one_answer: forall (e: event, f: event, r: RM) :: inflight e && inflight f && e targets r && f targets r &&
        (e is eMoved || e is eRefused) && (f is eMoved || f is eRefused) ==> e == f;
    invariant not_both: forall (e: eMove, f: event) :: inflight e && inflight f && (f is eMoved || f is eRefused) ==>
        !(f targets e.rm);
    invariant asking: forall (e: eAsk) :: inflight e ==> e.from is Asking;
    invariant verdict: forall (e: eVerdict, m: Manager) :: inflight e && e targets m ==> m is Asking;
    invariant telling: forall (e: eTell) :: inflight e ==>
        (e.from is Telling && (e.tm == COMMITTED || e.tm == ABORTED)) ||
        (e.from is Hiding && e.tm == HIDDEN && !backup(e.from));
    invariant told: forall (e: eTold, m: Manager) :: inflight e && e targets m ==> m is Telling || m is Hiding;
    invariant one_ask: forall (e: eAsk, f: eAsk) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_verdict: forall (e: eVerdict, f: eVerdict, m: Manager) ::
        inflight e && inflight f && e targets m && f targets m ==> e == f;
    invariant asked_once: forall (e: eAsk, f: eVerdict) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_tell: forall (e: eTell, f: eTell) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_told: forall (e: eTold, f: eTold, m: Manager) ::
        inflight e && inflight f && e targets m && f targets m ==> e == f;
    invariant told_once: forall (e: eTell, f: eTold) :: inflight e && inflight f ==> !(f targets e.from);
}
// The board knows first: an RM's state, and the answer on its way to it, are what the board recorded
Lemma recorded {
    invariant prepared: forall (r: RM, b: Board) :: b == board() && r in b.prepared ==>
        r is Prepared || (r is Working && exists (e: eMoved) :: inflight e && e targets r && e.move == PREPARE);
    invariant prepared_once: forall (r: RM, b: Board, e: eMove) :: b == board() && inflight e && e.rm == r &&
        r is Working ==> !(r in b.prepared);
    invariant still_prepared: forall (r: RM, b: Board, e: eMove) :: b == board() && inflight e && e.rm == r &&
        r is Prepared ==> r in b.prepared;
    invariant refused_prepared: forall (r: RM, b: Board, e: eRefused) :: b == board() && inflight e && e targets r ==>
        (r is Prepared <==> r in b.prepared);
    invariant moved_prepared: forall (r: RM, b: Board, e: eMoved) :: b == board() && inflight e && e targets r ==>
        (e.move == PREPARE <==> r in b.prepared) && (e.move == ABORT ==> r in b.aborted) && (e.move == COMMIT ==> b.committed);
    invariant aborted: forall (r: RM, b: Board) :: b == board() && r is Aborted ==> r in b.aborted;
    invariant committed: forall (r: RM, b: Board) :: b == board() && r is Committed ==> b.committed;
    invariant aborted_ends: forall (r: RM, b: Board) :: b == board() && r in b.aborted ==>
        r is Aborted || exists (e: eMoved) :: inflight e && e targets r && e.move == ABORT;
    invariant aborted_rms: forall (m: machine, b: Board) :: b == board() && m in b.aborted ==> m is RM;
}

// r has neither prepared nor ended: a move of its could still abort it on its own
pure undecided(r: RM, b: Board): bool = r is Start || (r is Working && !(r in b.prepared) &&
    !(exists (e: eMoved) :: inflight e && e targets r));
// what makes committing safe: every RM prepared, and none aborted since
pure commitSafe(b: Board): bool = forall (r: RM) :: !(r in b.aborted) && !undecided(r, b);

// The decision goes INIT, then the TM's, then HIDDEN, then the backup's; a commit is only written when it is safe, an
// abort when nobody committed
Lemma decision {
    invariant tm_writes_first: forall (e: eTell, b: Board) :: b == board() && inflight e && e.tm != HIDDEN ==>
        (backup(e.from) <==> b.tm == HIDDEN) && (!backup(e.from) ==> b.tm == INIT);
    invariant tm_told: forall (m: Manager, b: Board) :: b == board() && !backup(m) && (m is Start || m is Asking) ==> b.tm == INIT;
    invariant not_hidden: forall (m: Manager, b: Board) :: b == board() && !backup(m) && m is Telling ==> b.tm != HIDDEN;
    invariant hiding: forall (m: Manager, b: Board) :: b == board() && !backup(m) && m is Hiding ==>
        b.tm != HIDDEN || exists (e: eTold) :: inflight e && e targets m;
    invariant backup_asks: forall (m: Manager, b: Board, e: eVerdict) :: b == board() && backup(m) && inflight e && e targets m &&
        e.verdict != WAIT ==> b.tm == HIDDEN;
    invariant may_commit: forall (e: eVerdict, b: Board) :: b == board() && inflight e && e.verdict == MAY_COMMIT ==> commitSafe(b);
    invariant may_abort: forall (e: eVerdict, b: Board) :: b == board() && inflight e && e.verdict == MAY_ABORT ==> !b.committed;
    invariant tell_commit: forall (e: eTell, b: Board) :: b == board() && inflight e && e.tm == COMMITTED ==> commitSafe(b);
    invariant tell_abort: forall (e: eTell, b: Board) :: b == board() && inflight e && e.tm == ABORTED ==> !b.committed;
    invariant commit_safe: forall (b: Board) :: b == board() && (b.tm == COMMITTED || b.committed) ==> commitSafe(b);
    invariant abort_safe: forall (b: Board) :: b == board() && b.tm == ABORTED ==> !b.committed;
}
Theorem Consistency {
    invariant consistent: forall (r1: RM, r2: RM) :: !(r1 is Aborted && r2 is Committed);
}

// 2PCwithBTM.cfg: INVARIANTS TypeOK Consistency for 3 RMs, RMMAYFAIL and TMMAYFAIL true; here any. TypeOK is P's typing.
Proof _2PCwithBTM_cfg {
    prove system;
    prove one_at_a_time using system;
    prove recorded using system, one_at_a_time;
    prove decision using system, one_at_a_time, recorded;
    prove Consistency using system, recorded, decision;
}
