// SimpleRegular.tla as P: Simple.p with each x[p] a regular register, where a read that overlaps a write may return the
// old value or the new one. TLA's x[p] is the set of values a read may get: {0} and {1} are the register machine's
// Stable state, {0, 1} its Writing state, between a1 (the write request) and a2 (its eSettle step, which answers the
// writer). A process's pc: a1 and a2 are Writing, b is Reading; y[p], which nobody else reads, is a variable of process
// p. TLA's ring of N, left(p) = p - 1 % N, is any function left here. P differs: b reads x and writes y in one TLA
// step; here the value travels in between, so the proof speaks of the last process whose read was served.

event eWrite: (from: Proc, val: int);
event eSettle: (from: Proc); // a register's own step, the end of a write
event eWritten;
event eRead: (from: Proc);
event eValue: (val: int);

pure x(p: Proc): Reg;
pure left(p: Proc): Proc;
init-condition forall (p: Proc) :: x(p) is Reg && left(p) is Proc;
init-condition forall (p: Proc, q: Proc) :: p != q ==> x(p) != x(q);
init-condition exists (p: Proc) :: p is Proc; // NAssump: N > 0

machine Reg {
    var old: int; // the value before the write going on
    var val: int;
    start state Stable {
        on eWrite do (m: (from: Proc, val: int)) {
            old = val;
            val = m.val;
            send this, eSettle, (from = m.from,);
            goto Writing;
        }
        on eRead do (m: (from: Proc)) { send m.from, eValue, (val = val,); }
    }
    state Writing {
        on eRead do (m: (from: Proc)) {
            if ($) {
                send m.from, eValue, (val = old,);
            } else {
                send m.from, eValue, (val = val,);
            }
        }
        on eSettle do (m: (from: Proc)) {
            send m.from, eWritten;
            goto Stable;
        }
    }
}
init-condition forall (r: Reg) :: r.val == 0 && r.old == 0;

machine Proc {
    var y: int;
    start state Start {
        entry {
            send x(this), eWrite, (from = this, val = 1);
            goto Writing;
        }
    }
    state Writing { // a1, a2
        on eWritten do {
            send x(left(this)), eRead, (from = this,);
            goto Reading;
        }
    }
    state Reading { // b
        on eValue do (m: (val: int)) {
            y = m.val;
            goto Done;
        }
    }
    state Done {}
}
init-condition forall (p: Proc) :: p.y == 0;

Lemma memory {
    invariant registers: forall (p: Proc) :: x(p) is Reg && left(p) is Proc;
    invariant own: forall (p: Proc, q: Proc) :: p != q ==> x(p) != x(q);
    invariant write_to: forall (e: eWrite, m: machine) :: sent e ==>
        e.from is Proc && e.val == 1 && (e targets m ==> m == x(e.from));
    invariant settle_to: forall (e: eSettle, m: machine) :: sent e ==>
        e.from is Proc && (e targets m ==> m == x(e.from));
    invariant read_to: forall (e: eRead, m: machine) :: sent e ==>
        e.from is Proc && (e targets m ==> m == x(left(e.from)));
    invariant answers: forall (e: event, m: machine) ::
        sent e && e targets m && (e is eWritten || e is eValue) ==> m is Proc;
}
// TypeOK: x and y hold 0 or 1
Theorem TypeOK {
    invariant x_bit: forall (r: Reg) :: (r.val == 0 || r.val == 1) && (r.old == 0 || r.old == 1);
    invariant y_bit: forall (p: Proc) :: p.y == 0 || p.y == 1;
    invariant value_bit: forall (e: eValue) :: sent e ==> e.val == 0 || e.val == 1;
}
// A process has one request or answer on its way at most, the one its state waits for; a write's request turns into
// eSettle, then into the answer
Lemma one_at_a_time {
    invariant own_write: forall (p: Proc) :: x(p) is Writing ==> p is Writing;
    invariant writing: forall (e: eWrite) :: inflight e ==> e.from is Writing && x(e.from) is Stable;
    invariant settling: forall (e: eSettle) :: inflight e ==> e.from is Writing && x(e.from) is Writing;
    invariant written: forall (e: eWritten, p: Proc) :: inflight e && e targets p ==> p is Writing && x(p) is Stable;
    invariant not_both: forall (e: eWrite, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_settle: forall (e: eSettle, f: eSettle) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_written: forall (e: eWritten, f: eWritten, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant reading: forall (e: eRead) :: inflight e ==> e.from is Reading;
    invariant value: forall (e: eValue, p: Proc) :: inflight e && e targets p ==> p is Reading;
    invariant not_both_read: forall (e: eRead, f: eValue) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_value: forall (e: eValue, f: eValue, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
}
// p's read was served: its y is decided, though it may not have heard yet
pure served(p: Proc): bool = p is Done || (exists (e: eValue) :: inflight e && e targets p);
// p's y is, or will be, 1
pure one(p: Proc): bool = (p is Done && p.y == 1) || (exists (e: eValue) :: inflight e && e targets p && e.val == 1);

Theorem Inv {
    invariant x_writing: forall (p: Proc) :: x(p) is Writing ==> x(p).val == 1;
    invariant x_written: forall (e: eWritten, p: Proc) :: inflight e && e targets p ==> x(p).val == 1;
    // Inv's second conjunct: a process at b or done has x = {1}
    invariant x_set: forall (p: Proc) :: p is Reading || p is Done ==> x(p).val == 1 && x(p) is Stable;
    // its third: some read isn't served yet, or some y is 1. The last read served finds every x written.
    invariant some: (exists (p: Proc) :: !served(p)) || (exists (p: Proc) :: one(p));
}
// PCorrect: when all are done, some y is 1
Theorem PCorrect {
    invariant pcorrect: (forall (p: Proc) :: p is Done) ==> exists (p: Proc) :: p.y == 1;
}

// SimpleRegular.cfg: INVARIANTS PCorrect TypeOK Inv, for N = 8; here for any N.
Proof SimpleRegular_cfg {
    prove memory;
    prove TypeOK using memory;
    prove one_at_a_time using memory;
    prove Inv using memory, one_at_a_time;
    prove PCorrect using memory, one_at_a_time, Inv;
}

// SimpleRegular_proof.tla: theorems TypeCorrect (TypeOK) and InvInvariant (Inv)
Proof SimpleRegular_proof {
    prove memory;
    prove TypeOK using memory;
    prove one_at_a_time using memory;
    prove Inv using memory, one_at_a_time;
    prove PCorrect using memory, one_at_a_time, Inv;
}

// SimpleRegular.tla: not translated: its own theorems, Correctness and Correctness2 (PCorrect), would be a second proof
// of this name; SimpleRegular_proof above proves them too.
