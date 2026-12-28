// DijkstraMutex.tla as P: Dijkstra's 1965 mutual exclusion algorithm, for any number of processes over shared memory.
// Each shared variable is a machine serving reads and writes, one atomic step each: process p's flags b(p) and c(p),
// and the turn k. TLA's b and c start TRUE and go FALSE, the flags here start down and go up: up is TLA's FALSE. A
// process sends a request and waits for the answer in the P state of its pc, for writes too, as messages arrive in any
// order: Li0 RaisingB, Li1 ReadingTurn, Li2 LoweringC, Li3a RereadingTurn, Li3b ReadingB, Li3c TakingTurn, Li4a
// RaisingC, Li4b Checking, cs Critical, Li5 LeavingC, Li6 LeavingB, ncs the choice after it. TLA's temp at Li4b is rest
// and asked. The steps are TLA's: Li4b already reads the other processes' c one at a time.

event eWrite: (from: Proc, up: bool);
event eWritten;
event eRead: (from: Proc);
event eFlag: (up: bool);
event eWriteTurn: (from: Proc, next: Proc);
event eTurnWritten;
event eReadTurn: (from: Proc);
event eTurn: (of: Proc);
event eLeave: (p: Proc); // a process's own step out of the critical section, sent as it enters

pure procs(): set[machine]; // Proc
pure b(p: Proc): Flag;
pure c(p: Proc): Flag;
pure turn(): Turn;
pure first(): Proc; // k at the start, any process
init-condition forall (m: machine) :: m in procs() == (m is Proc);
init-condition forall (p: Proc) :: b(p) is Flag && c(p) is Flag;
init-condition forall (p: Proc, q: Proc) :: b(p) != c(q) && (p != q ==> b(p) != b(q) && c(p) != c(q));
init-condition turn() is Turn && first() is Proc;

machine Flag {
    var up: bool;
    start state Serving {
        on eWrite do (m: (from: Proc, up: bool)) {
            up = m.up;
            send m.from, eWritten;
        }
        on eRead do (m: (from: Proc)) { send m.from, eFlag, (up = up,); }
    }
}
init-condition forall (f: Flag) :: !f.up;

machine Turn {
    var of: Proc;
    start state Start {
        entry {
            of = first();
            goto Serving;
        }
    }
    state Serving {
        on eWriteTurn do (m: (from: Proc, next: Proc)) {
            of = m.next;
            send m.from, eTurnWritten;
        }
        on eReadTurn do (m: (from: Proc)) { send m.from, eTurn, (of = of,); }
    }
}

machine Proc {
    var rest: set[machine]; // the processes Li4b has yet to check
    var asked: machine;     // the one it is checking

    start state Start {
        entry { Try(); }
    }
    state RaisingB { // Li0
        on eWritten do { LookAtTurn(); }
    }
    state ReadingTurn { // Li1
        on eTurn do (m: (of: Proc)) {
            if (m.of == this) {
                send c(this), eWrite, (from = this, up = true);
                goto RaisingC;
            }
            send c(this), eWrite, (from = this, up = false);
            goto LoweringC;
        }
    }
    state LoweringC { // Li2
        on eWritten do {
            send turn(), eReadTurn, (from = this,);
            goto RereadingTurn;
        }
    }
    state RereadingTurn { // Li3a
        on eTurn do (m: (of: Proc)) {
            send b(m.of), eRead, (from = this,);
            goto ReadingB;
        }
    }
    state ReadingB { // Li3b
        on eFlag do (m: (up: bool)) {
            if (m.up) {
                LookAtTurn();
            }
            send turn(), eWriteTurn, (from = this, next = this);
            goto TakingTurn;
        }
    }
    state TakingTurn { // Li3c
        on eTurnWritten do { LookAtTurn(); }
    }
    state RaisingC { // Li4a
        on eWritten do {
            rest = procs();
            rest -= (this);
            Check();
        }
    }
    state Checking { // Li4b
        on eFlag do (m: (up: bool)) {
            if (m.up) {
                LookAtTurn();
            }
            Check();
        }
    }
    state Critical { // cs
        on eLeave do {
            send c(this), eWrite, (from = this, up = false);
            goto LeavingC;
        }
    }
    state LeavingC { // Li5
        on eWritten do {
            send b(this), eWrite, (from = this, up = false);
            goto LeavingB;
        }
    }
    state LeavingB { // Li6
        on eWritten do {
            if ($) { // ncs: a process may stay there for good
                goto Stopped;
            }
            Try();
        }
    }
    state Stopped {}

    fun Try() {
        send b(this), eWrite, (from = this, up = true);
        goto RaisingB;
    }
    fun LookAtTurn() {
        send turn(), eReadTurn, (from = this,);
        goto ReadingTurn;
    }
    // asks for the c of a process not checked yet, or enters once all are
    fun Check() {
        if (sizeof(rest) == 0) {
            send this, eLeave, (p = this,);
            goto Critical;
        }
        asked = choose(rest);
        rest -= (asked);
        send c(asked as Proc), eRead, (from = this,);
        goto Checking;
    }
}

Lemma memory {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc);
    invariant flags: forall (p: Proc) :: b(p) is Flag && c(p) is Flag;
    invariant own: forall (p: Proc, q: Proc) :: b(p) != c(q) && (p != q ==> b(p) != b(q) && c(p) != c(q));
    invariant turns: turn() is Turn && first() is Proc;
    invariant turn_of: forall (t: Turn) :: t is Serving ==> t.of is Proc;
    invariant others: forall (p: Proc, m: machine) :: p is Checking && (m in p.rest || m == p.asked) ==>
        m is Proc && m != p;
}
// Requests go to the memory, answers to the process that asked
Lemma routing {
    invariant write_from: forall (e: eWrite) :: sent e ==> e.from is Proc;
    invariant write_to: forall (e: eWrite, m: machine) :: sent e && e targets m ==> m == b(e.from) || m == c(e.from);
    invariant read_from: forall (e: eRead) :: sent e ==> e.from is Proc;
    invariant read_to: forall (e: eRead, m: machine) :: sent e && e targets m ==> m is Flag;
    invariant write_turn: forall (e: eWriteTurn, m: machine) :: sent e ==>
        e.from is Proc && e.next == e.from && (e targets m ==> m == turn());
    invariant read_turn: forall (e: eReadTurn, m: machine) :: sent e ==>
        e.from is Proc && (e targets m ==> m == turn());
    invariant turn_told: forall (e: eTurn) :: sent e ==> e.of is Proc;
    invariant answers: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eWritten || e is eFlag || e is eTurnWritten || e is eTurn || e is eLeave) ==> m is Proc;
}
// p waits for a flag's write, or for its value
pure writing(p: Proc): bool = p is RaisingB || p is LeavingB || p is LoweringC || p is RaisingC || p is LeavingC;
pure reading(p: Proc): bool = p is ReadingB || p is Checking;
// A process has one request or answer about flags on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant write_b: forall (e: eWrite) :: inflight e && e targets b(e.from) ==>
        e.from is RaisingB || e.from is LeavingB;
    invariant write_c: forall (e: eWrite) :: inflight e && e targets c(e.from) ==>
        (e.up && e.from is RaisingC) || (!e.up && (e.from is LoweringC || e.from is LeavingC));
    invariant written: forall (e: eWritten, p: Proc) :: inflight e && e targets p ==> writing(p);
    invariant not_both: forall (e: eWrite, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_written: forall (e: eWritten, f: eWritten, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant read: forall (e: eRead) :: inflight e ==> reading(e.from);
    invariant read_c: forall (e: eRead, m: machine) :: inflight e && e.from is Checking && e targets m ==>
        forall (q: Proc) :: q == e.from.asked ==> m == c(q);
    invariant flag: forall (e: eFlag, p: Proc) :: inflight e && e targets p ==> reading(p);
    invariant not_both_read: forall (e: eRead, f: eFlag) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_flag: forall (e: eFlag, f: eFlag, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
}

// p has seen q's c down at Li4b, since it raised its own
pure passed(p: Proc, q: Proc): bool = p is Critical || (p is Checking && !(q in p.rest) &&
    (q != p.asked || (exists (e: eFlag) :: inflight e && e targets p && !e.up)));

// Why it is safe: a process's c is up from before it checks the others until it leaves, so no two pass each other
Theorem Passing {
    invariant c_raised: forall (p: Proc, f: Flag, e: eWritten) ::
        f == c(p) && p is RaisingC && inflight e && e targets p ==> f.up;
    invariant c_up: forall (p: Proc, f: Flag) :: f == c(p) && (p is Checking || p is Critical) ==> f.up;
    invariant one_way: forall (p: Proc, q: Proc) :: p != q && passed(p, q) ==> !passed(q, p);
}
Theorem MutualExclusion {
    invariant mutex: forall (p: Proc, q: Proc) :: p is Critical && q is Critical ==> p == q;
}

// LSpec-model/MC.cfg: INVARIANT MutualExclusion, for 3 processes; here any number. PROPERTY DeadlockFreedom (~>) is
// PTst's spec DeadlockFreedom.
Proof LSpec_model_MC_cfg {
    prove memory, routing;
    prove one_at_a_time using memory, routing;
    prove Passing, MutualExclusion using memory, routing, one_at_a_time;
}

// Safety-4-processors/MC.cfg: INVARIANT MutualExclusion, for 4 processes; here any number
Proof Safety_4_processors_MC_cfg {
    prove memory, routing;
    prove one_at_a_time using memory, routing;
    prove Passing, MutualExclusion using memory, routing, one_at_a_time;
}
