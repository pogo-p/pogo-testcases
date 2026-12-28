// Peterson.tla as P: Peterson's mutual exclusion for two processes over shared memory. Each shared variable is a
// machine serving reads and writes, one atomic step each: c[p] is p's Flag, turn is the Turn. A process sends a request
// and waits for the answer in the P state of its pc, for writes too, as messages arrive in any order: a1 Raising, a2
// Yielding, a3 ReadingFlag and ReadingTurn, cs Critical, a4 Lowering. P differs: a3 tests c[other] and turn in one
// TLA step, here in two reads, and tries again when neither lets it in, so this proves the finer-grained algorithm.

event eWriteFlag: (from: Proc, up: bool);
event eReadFlag: (from: Proc);
event eFlagWritten;
event eFlag: (up: bool);
event eWriteTurn: (from: Proc, next: Proc);
event eReadTurn: (from: Proc);
event eTurnWritten;
event eTurn: (of: Proc);
event eLeave;            // a process's own step out of the critical section
event eEntered: (p: Proc); // told to LockSpec
event eLeft: (p: Proc);

pure other(p: Proc): Proc;
pure flag(p: Proc): Flag;
pure turn(): Turn;
init-condition forall (p: Proc) :: other(p) is Proc && other(p) != p && other(other(p)) == p;
init-condition forall (p: Proc, q: Proc) :: p == q || q == other(p); // ProcSet = 1..2
init-condition forall (p: Proc) :: flag(p) is Flag;
init-condition forall (p: Proc, q: Proc) :: p != q ==> flag(p) != flag(q);
init-condition turn() is Turn;

machine Flag {
    var up: bool;
    start state Serving {
        on eWriteFlag do (m: (from: Proc, up: bool)) {
            up = m.up;
            send m.from, eFlagWritten;
        }
        on eReadFlag do (m: (from: Proc)) { send m.from, eFlag, (up = up,); }
    }
}
init-condition forall (f: Flag) :: !f.up;

machine Turn {
    var of: Proc; // any, as it only matters once both processes wrote it (TLA: 1)
    start state Serving {
        on eWriteTurn do (m: (from: Proc, next: Proc)) {
            of = m.next;
            send m.from, eTurnWritten;
        }
        on eReadTurn do (m: (from: Proc)) { send m.from, eTurn, (of = of,); }
    }
}

machine Proc {
    start state Idle { // a0
        entry { Raise(); }
    }
    state Raising { // a1
        on eFlagWritten do {
            send turn(), eWriteTurn, (from = this, next = other(this));
            goto Yielding;
        }
    }
    state Yielding { // a2
        on eTurnWritten do { Look(); }
    }
    state ReadingFlag { // a3, ~c[Other(self)]
        on eFlag do (m: (up: bool)) {
            if (!m.up) {
                Enter();
            }
            send turn(), eReadTurn, (from = this,);
            goto ReadingTurn;
        }
    }
    state ReadingTurn { // a3, turn = self
        on eTurn do (m: (of: Proc)) {
            if (m.of == this) {
                Enter();
            }
            Look();
        }
    }
    state Critical { // cs
        on eLeave do {
            announce eLeft, (p = this,);
            send flag(this), eWriteFlag, (from = this, up = false);
            goto Lowering;
        }
    }
    state Lowering { // a4
        on eFlagWritten do { Raise(); }
    }

    fun Raise() {
        send flag(this), eWriteFlag, (from = this, up = true);
        goto Raising;
    }
    fun Look() {
        send flag(other(this)), eReadFlag, (from = this,);
        goto ReadingFlag;
    }
    fun Enter() {
        announce eEntered, (p = this,);
        send this, eLeave;
        goto Critical;
    }
}

// Lock.tla's Spec, which Peterson refines (PROPERTY LSpec): the lock is taken only when free, and given back by its
// holder. Its other steps (l0 to l1) leave the lock alone. held is a variable, not a state: proofs can't name a spec's.
spec LockSpec observes eEntered, eLeft {
    var held: bool;
    var holder: Proc;
    start state Watching {
        on eEntered do (m: (p: Proc)) {
            assert !held, "entered while the lock is held";
            held = true;
            holder = m.p;
        }
        on eLeft do (m: (p: Proc)) {
            assert held && m.p == holder, "left a lock it doesn't hold";
            held = false;
        }
    }
}
init-condition !LockSpec.held;

Lemma memory {
    invariant others: forall (p: Proc) :: other(p) is Proc && other(p) != p && other(other(p)) == p;
    invariant two: forall (p: Proc, q: Proc) :: p == q || q == other(p);
    invariant flags: forall (p: Proc) :: flag(p) is Flag;
    invariant own_flag: forall (p: Proc, q: Proc) :: p != q ==> flag(p) != flag(q);
    invariant turn_is_turn: turn() is Turn;
}
// Requests go to the memory, answers to the process that asked
Lemma routing {
    invariant write_flag: forall (e: eWriteFlag, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == flag(e.from));
    invariant read_flag: forall (e: eReadFlag, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == flag(other(e.from)));
    invariant write_turn: forall (e: eWriteTurn, m: machine) :: sent e ==>
        e.from is Proc && e.next == other(e.from) && (e targets m ==> m == turn());
    invariant read_turn: forall (e: eReadTurn, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == turn());
    invariant answers: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eFlagWritten || e is eFlag || e is eTurnWritten || e is eTurn || e is eLeave) ==> m is Proc;
}
// A process has one request or answer on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant writing: forall (e: eWriteFlag) :: inflight e ==>
        (e.up && e.from is Raising) || (!e.up && e.from is Lowering);
    invariant written: forall (e: eFlagWritten, p: Proc) :: inflight e && e targets p ==> p is Raising || p is Lowering;
    invariant not_both: forall (e: eWriteFlag, f: eFlagWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_write: forall (e: eWriteFlag, f: eWriteFlag) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_written: forall (e: eFlagWritten, f: eFlagWritten, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant yielding: forall (e: eWriteTurn) :: inflight e ==> e.from is Yielding;
    invariant yielded: forall (e: eTurnWritten, p: Proc) :: inflight e && e targets p ==> p is Yielding;
    invariant not_both_turn: forall (e: eWriteTurn, f: eTurnWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_yield: forall (e: eWriteTurn, f: eWriteTurn) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_yielded: forall (e: eTurnWritten, f: eTurnWritten, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant reading_flag: forall (e: eReadFlag) :: inflight e ==> e.from is ReadingFlag;
    invariant flag_read: forall (e: eFlag, p: Proc) :: inflight e && e targets p ==> p is ReadingFlag;
    invariant not_both_flag: forall (e: eReadFlag, f: eFlag) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read_flag: forall (e: eReadFlag, f: eReadFlag) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_flag: forall (e: eFlag, f: eFlag, p: Proc) :: inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant reading_turn: forall (e: eReadTurn) :: inflight e ==> e.from is ReadingTurn;
    invariant turn_read: forall (e: eTurn, p: Proc) :: inflight e && e targets p ==> p is ReadingTurn;
    invariant not_both_read: forall (e: eReadTurn, f: eTurn) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read_turn: forall (e: eReadTurn, f: eReadTurn) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_turn: forall (e: eTurn, f: eTurn, p: Proc) :: inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant leaving: forall (e: eLeave, p: Proc) :: inflight e && e targets p ==> p is Critical;
    invariant one_leave: forall (e: eLeave, f: eLeave, p: Proc) :: inflight e && inflight f && e targets p && f targets p ==> e == f;
}

// p gave the turn away and hasn't left since: its write to turn is done
pure yielded(p: Proc): bool = p is ReadingFlag || p is ReadingTurn || p is Critical ||
    (p is Yielding && exists (e: eTurnWritten) :: inflight e && e targets p);
// p is in its critical section, or the answer that lets it in is on its way
pure admitted(p: Proc): bool = p is Critical ||
    (exists (e: eFlag) :: inflight e && e targets p && !e.up) ||
    (exists (e: eTurn) :: inflight e && e targets p && e.of == p);

Theorem Inv {
    // c[p] <=> pc[p] \in {a2, a3, cs, a4}
    invariant flag_up: forall (p: Proc, f: Flag) :: f == flag(p) &&
        (p is Yielding || p is ReadingFlag || p is ReadingTurn || p is Critical) ==> f.up;
    invariant flag_raised: forall (p: Proc, f: Flag, e: eFlagWritten) :: f == flag(p) && p is Raising && inflight e && e targets p ==> f.up;
    // an admitted process's turn it is, unless the other hasn't given the turn away
    invariant admitted_turn: forall (p: Proc, q: Proc, t: Turn) :: t == turn() && q != p && admitted(p) && yielded(q) ==> t.of == p;
    invariant mutex: forall (p: Proc, q: Proc) :: p is Critical && q is Critical ==> p == q;
}
Theorem Refinement {
    invariant held: forall (p: Proc) :: p is Critical ==> LockSpec.held && LockSpec.holder == p;
    invariant free: LockSpec.held ==> LockSpec.holder is Critical;
}

// Peterson.cfg: INVARIANTS TypeOK Inv, PROPERTY LSpec. TypeOK is P's typing; LSpec is LockSpec's asserts.
Proof Peterson_cfg {
    // one command: LockSpec's asserts are checked in each, and hold only with all of these
    prove memory, routing, one_at_a_time, Inv, Refinement;
}

// Peterson.tla's TLAPS theorems: Typing, IndInvariant and Refinement
Proof Peterson_proof {
    // one command: LockSpec's asserts are checked in each, and hold only with all of these
    prove memory, routing, one_at_a_time, Inv, Refinement;
}
