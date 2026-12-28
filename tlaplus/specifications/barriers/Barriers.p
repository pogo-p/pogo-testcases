// Barriers.tla as P: a reusable barrier built from a lock, a counter and two semaphores, for any number of processes.
// Each shared variable is a machine serving requests, one atomic step each, and answering each: the Lock (lock), the
// Rdv counter (rdv) and the two Gates (gate_1, gate_2). A process waits for each answer in a P state named for its pc:
// a0 Outside, a1 Locking1, a2 Adding, a3 Testing1, a4 Opening1, a5 Unlocking1, a6 Waiting1, a7 Locking2, a8
// Subtracting, a9 Testing2, a10 Opening2, a11 Unlocking2, a12 Waiting2. A Gate defers waits while it is closed. P
// differs: a request takes effect when it is served. The counter and gates also keep who they count (Rdv's present and
// absent, a Gate's waiting): auxiliary variables, so that TLA's Cardinality facts are about sets. Refinement of
// Barrier.tla is spec BSpec, told of each b0 step (eArrive) and of b1 (gate_2 opening).

event eAcquire: (from: Proc);
event eGranted;
event eRelease: (from: Proc);
event eReleased;
event eAdd: (from: Proc);
event eSub: (from: Proc);
event eDone;
event eReadRdv: (from: Proc);
event eRdv: (v: int);
event eSignal: (from: Proc);
event eSignalled;
event eWait: (from: Proc);
event ePass;
event eGo;                   // a0's step, a process's own
event eArrive: (p: Proc);    // b0, told to specs
event eOpened: (gate: Gate); // told to specs

pure procs(): set[machine]; // ProcSet
pure n(): int;              // N
pure lock(): Lock;
pure rdv(): Rdv;
pure gate1(): Gate;
pure gate2(): Gate;
init-condition forall (m: machine) :: m in procs() == (m is Proc);
init-condition n() == sizeof(procs());
init-condition lock() is Lock && rdv() is Rdv && gate1() is Gate && gate2() is Gate && gate1() != gate2();
init-condition (forall (l: Lock) :: l == lock()) && (forall (r: Rdv) :: r == rdv()) &&
    forall (g: Gate) :: g == gate1() || g == gate2();

machine Lock {
    var holder: machine;
    start state Free {
        on eAcquire do (m: (from: Proc)) {
            holder = m.from;
            send m.from, eGranted;
            goto Held;
        }
    }
    state Held {
        defer eAcquire;
        on eRelease do (m: (from: Proc)) {
            send m.from, eReleased;
            goto Free;
        }
    }
}

machine Rdv {
    var v: int;
    var present: set[machine]; // counted: in a3..a8
    var absent: set[machine];
    start state Start {
        defer eAdd, eSub, eReadRdv;
        entry {
            absent = procs();
            goto Serving;
        }
    }
    state Serving {
        on eAdd do (m: (from: Proc)) {
            v = v + 1;
            present += (m.from);
            absent -= (m.from);
            send m.from, eDone;
        }
        on eSub do (m: (from: Proc)) {
            v = v - 1;
            present -= (m.from);
            absent += (m.from);
            send m.from, eDone;
        }
        on eReadRdv do (m: (from: Proc)) { send m.from, eRdv, (v = v,); }
    }
}
init-condition forall (r: Rdv) :: r.v == 0 && sizeof(r.present) == 0 && sizeof(r.absent) == 0;

machine Gate {
    var v: int;
    var waiting: set[machine]; // to pass before it closes again
    start state Closed {
        defer eWait;
        on eSignal do (m: (from: Proc)) { Signal(m.from); }
    }
    state Open {
        on eWait do (m: (from: Proc)) {
            v = v - 1;
            waiting -= (m.from);
            send m.from, ePass;
            if (v == 0) {
                goto Closed;
            }
        }
    }
    fun Signal(from: Proc) {
        v = v + n();
        waiting = procs();
        announce eOpened, (gate = this,);
        send from, eSignalled;
        goto Open;
    }
}
init-condition forall (g: Gate) :: g.v == 0 && sizeof(g.waiting) == 0;

machine Proc {
    start state Start {
        entry { Arrive(); }
    }
    state Outside { // a0
        on eGo do { Arrive(); }
    }
    state Locking1 { // a1
        on eGranted do {
            send rdv(), eAdd, (from = this,);
            goto Adding;
        }
    }
    state Adding { // a2
        on eDone do {
            send rdv(), eReadRdv, (from = this,);
            goto Testing1;
        }
    }
    state Testing1 { // a3
        on eRdv do (m: (v: int)) {
            if (m.v == n()) {
                send gate1(), eSignal, (from = this,);
                goto Opening1;
            }
            Unlock1();
        }
    }
    state Opening1 { // a4
        on eSignalled do { Unlock1(); }
    }
    state Unlocking1 { // a5
        on eReleased do {
            send gate1(), eWait, (from = this,);
            goto Waiting1;
        }
    }
    state Waiting1 { // a6
        on ePass do {
            send lock(), eAcquire, (from = this,);
            goto Locking2;
        }
    }
    state Locking2 { // a7
        on eGranted do {
            send rdv(), eSub, (from = this,);
            goto Subtracting;
        }
    }
    state Subtracting { // a8
        on eDone do {
            send rdv(), eReadRdv, (from = this,);
            goto Testing2;
        }
    }
    state Testing2 { // a9
        on eRdv do (m: (v: int)) {
            if (m.v == 0) {
                send gate2(), eSignal, (from = this,);
                goto Opening2;
            }
            Unlock2();
        }
    }
    state Opening2 { // a10
        on eSignalled do { Unlock2(); }
    }
    state Unlocking2 { // a11
        on eReleased do {
            send gate2(), eWait, (from = this,);
            goto Waiting2;
        }
    }
    state Waiting2 { // a12
        on ePass do {
            send this, eGo;
            goto Outside;
        }
    }

    fun Arrive() { // a0's step
        announce eArrive, (p = this,);
        send lock(), eAcquire, (from = this,);
        goto Locking1;
    }
    fun Unlock1() {
        send lock(), eRelease, (from = this,);
        goto Unlocking1;
    }
    fun Unlock2() {
        send lock(), eRelease, (from = this,);
        goto Unlocking2;
    }
}

// Barrier.tla through pc_translation: a1..a10 are b1, a0 is b0, a11 and a12 are b0 while gate_2 is open
spec BSpec observes eArrive, eOpened {
    var inside: set[machine]; // at b1
    start state Watching {
        on eArrive do (m: (p: Proc)) {
            assert !(m.p in inside), "b0 by a process at b1";
            inside += (m.p);
        }
        on eOpened do (m: (gate: Gate)) {
            if (m.gate == gate2()) {
                assert inside == procs(), "b1 with a process at b0";
                inside = default(set[machine]);
            }
        }
    }
}
init-condition BSpec.inside == default(set[machine]);

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc);
    invariant size: n() == sizeof(procs());
    invariant shared: lock() is Lock && rdv() is Rdv && gate1() is Gate && gate2() is Gate && gate1() != gate2();
    invariant one_lock: forall (l: Lock) :: l == lock();
    invariant one_rdv: forall (r: Rdv) :: r == rdv();
    invariant two_gates: forall (g: Gate) :: g == gate1() || g == gate2();
}
// Requests go to the shared variable named, answers to the process that asked
Lemma routing {
    invariant to_lock: forall (e: event, m: machine) :: sent e && e targets m && (e is eAcquire || e is eRelease) ==>
        m == lock();
    invariant to_rdv: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eAdd || e is eSub || e is eReadRdv) ==> m == rdv();
    invariant to_gate: forall (e: event, m: machine) :: sent e && e targets m && (e is eSignal || e is eWait) ==>
        m is Gate;
    invariant to_proc: forall (e: event, m: machine) :: sent e && e targets m && (e is eGranted || e is eReleased ||
        e is eDone || e is eRdv || e is eSignalled || e is ePass || e is eGo) ==> m is Proc;
    invariant from_proc: (forall (e: eAcquire) :: sent e ==> e.from is Proc) &&
        (forall (e: eRelease) :: sent e ==> e.from is Proc) && (forall (e: eAdd) :: sent e ==> e.from is Proc) &&
        (forall (e: eSub) :: sent e ==> e.from is Proc) && (forall (e: eReadRdv) :: sent e ==> e.from is Proc) &&
        (forall (e: eSignal) :: sent e ==> e.from is Proc) && (forall (e: eWait) :: sent e ==> e.from is Proc);
    invariant holder: lock() is Held ==> lock().holder is Proc;
}

pure granted(p: Proc): bool = exists (e: eGranted) :: inflight e && e targets p;
pure releasing(p: Proc): bool = exists (e: eRelease) :: inflight e && e.from == p;
pure passed(p: Proc): bool = exists (e: ePass) :: inflight e && e targets p;
pure holding(p: Proc): bool = lock() is Held && lock().holder == p;
// TLA's pc, from the P state and how far the process's own request has got
pure atA0(p: Proc): bool = p is Start || p is Outside || (p is Waiting2 && passed(p));
pure early(p: Proc): bool = atA0(p) || p is Locking1 || p is Adding || p is Testing1 ||
    (p is Opening1 && gate1() is Closed); // a0..a4
pure chamber1(p: Proc): bool = (p is Opening1 && gate1() is Open) || p is Unlocking1 ||
    (p is Waiting1 && !passed(p)); // a5, a6
pure mid2(p: Proc): bool = (p is Waiting1 && passed(p)) || p is Locking2 || p is Subtracting || p is Testing2 ||
    (p is Opening2 && gate2() is Closed); // a7..a10
pure chamber2(p: Proc): bool = (p is Opening2 && gate2() is Open) || p is Unlocking2 ||
    (p is Waiting2 && !passed(p)); // a11, a12
// in the lock's critical section: TLA's lockcs, a2..a5 and a8..a11
pure inCS(p: Proc): bool = (p is Locking1 && granted(p)) || p is Adding || p is Testing1 || p is Opening1 ||
    (p is Unlocking1 && releasing(p)) || (p is Locking2 && granted(p)) || p is Subtracting || p is Testing2 ||
    p is Opening2 || (p is Unlocking2 && releasing(p));

// One request or answer of a process's on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant acquire: forall (e: eAcquire) :: inflight e ==> (e.from is Locking1 || e.from is Locking2) &&
        !granted(e.from) && !holding(e.from);
    invariant grant: forall (e: eGranted, p: Proc) :: inflight e && e targets p ==>
        (p is Locking1 || p is Locking2) && holding(p);
    invariant release: forall (e: eRelease) :: inflight e ==> (e.from is Unlocking1 || e.from is Unlocking2) &&
        holding(e.from);
    invariant released: forall (e: eReleased, p: Proc) :: inflight e && e targets p ==>
        (p is Unlocking1 || p is Unlocking2) && !releasing(p) && !holding(p);
    invariant cs: forall (p: Proc) :: holding(p) == inCS(p);
    invariant unlocking: forall (p: Proc) :: (p is Unlocking1 || p is Unlocking2) ==>
        releasing(p) || exists (e: eReleased) :: inflight e && e targets p;
    invariant locking: forall (p: Proc) :: (p is Locking1 || p is Locking2) ==>
        granted(p) || exists (e: eAcquire) :: inflight e && e.from == p;
    invariant one_acquire: forall (e: eAcquire, f: eAcquire) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_grant: forall (e: eGranted, f: eGranted) :: inflight e && inflight f ==> e == f;
    invariant one_release: forall (e: eRelease, f: eRelease) :: inflight e && inflight f ==> e == f;
    invariant one_released: forall (e: eReleased, f: eReleased, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant grant_or_release: forall (e: eGranted, f: eRelease) :: !(inflight e && inflight f);
    invariant add: forall (e: eAdd) :: inflight e ==> e.from is Adding;
    invariant sub: forall (e: eSub) :: inflight e ==> e.from is Subtracting;
    invariant done: forall (e: eDone, p: Proc) :: inflight e && e targets p ==> p is Adding || p is Subtracting;
    invariant counting: forall (p: Proc) :: (p is Adding || p is Subtracting) ==>
        (exists (e: eDone) :: inflight e && e targets p) || (exists (e: eAdd) :: inflight e && e.from == p) ||
            (exists (e: eSub) :: inflight e && e.from == p);
    invariant one_add: forall (e: eAdd, f: eAdd) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_sub: forall (e: eSub, f: eSub) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_done: forall (e: eDone, f: eDone, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant add_or_done: forall (e: eAdd, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant sub_or_done: forall (e: eSub, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant read: forall (e: eReadRdv) :: inflight e ==> e.from is Testing1 || e.from is Testing2;
    invariant told: forall (e: eRdv, p: Proc) :: inflight e && e targets p ==>
        (p is Testing1 || p is Testing2) && e.v == rdv().v;
    invariant one_read: forall (e: eReadRdv, f: eReadRdv) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_told: forall (e: eRdv, f: eRdv, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant read_or_told: forall (e: eReadRdv, f: eRdv) :: inflight e && inflight f ==> !(f targets e.from);
    invariant signal: forall (e: eSignal, m: machine) :: inflight e ==>
        ((e.from is Opening1 && (e targets m ==> m == gate1())) ||
            (e.from is Opening2 && (e targets m ==> m == gate2()))) &&
        !(exists (f: eSignalled) :: inflight f && f targets e.from);
    invariant signalled: forall (e: eSignalled, p: Proc) :: inflight e && e targets p ==>
        p is Opening1 || p is Opening2;
    invariant opening: forall (p: Proc) :: (p is Opening1 || p is Opening2) ==>
        (exists (e: eSignalled) :: inflight e && e targets p) || exists (e: eSignal) :: inflight e && e.from == p;
    invariant one_signal: forall (e: eSignal, f: eSignal) :: inflight e && inflight f ==> e == f;
    invariant one_signalled: forall (e: eSignalled, f: eSignalled) :: inflight e && inflight f ==> e == f;
    invariant wait: forall (e: eWait, m: machine) :: inflight e ==>
        (e.from is Waiting1 && (e targets m ==> m == gate1())) ||
        (e.from is Waiting2 && (e targets m ==> m == gate2()));
    invariant pass: forall (e: ePass, p: Proc) :: inflight e && e targets p ==> p is Waiting1 || p is Waiting2;
    invariant one_wait: forall (e: eWait, f: eWait) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_pass: forall (e: ePass, f: ePass, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant wait_or_pass: forall (e: eWait, f: ePass) :: inflight e && inflight f ==> !(f targets e.from);
    invariant waiting: forall (p: Proc) :: (p is Waiting1 || p is Waiting2) ==>
        passed(p) || exists (e: eWait) :: inflight e && e.from == p;
    invariant go: forall (e: eGo, p: Proc) :: inflight e && e targets p ==> p is Outside;
    invariant one_go: forall (e: eGo, f: eGo, p: Proc) :: inflight e && inflight f && e targets p && f targets p ==>
        e == f;
    invariant outside: forall (p: Proc) :: p is Outside ==> exists (e: eGo) :: inflight e && e targets p;
}

// Inv, LockInv and FlushInv
Theorem Inv {
    // rdv is the number of processes in a3..a8
    invariant rdv_start: rdv() is Start ==> rdv().v == 0 && sizeof(rdv().present) == 0 && forall (p: Proc) ::
        atA0(p) || p is Locking1 || (p is Adding && exists (e: eAdd) :: inflight e && e.from == p);
    // a signal goes to a closed gate, and the gate is open once it is answered
    invariant to_closed: forall (e: eSignal, g: Gate) :: inflight e && e targets g ==> g is Closed;
    invariant signalled_open: forall (e: eSignalled, p: Proc) :: inflight e && e targets p ==>
        (p is Opening1 ==> gate1() is Open) && (p is Opening2 ==> gate2() is Open);
    invariant rdv_count: rdv() is Serving ==> rdv().v == sizeof(rdv().present) &&
        n() - rdv().v == sizeof(rdv().absent);
    invariant rdv_sets: forall (m: machine) :: rdv() is Serving ==>
        (m in rdv().present || m in rdv().absent) == (m is Proc) && !(m in rdv().present && m in rdv().absent);
    invariant present: forall (p: Proc) :: (p is Testing1 || p is Opening1 || p is Unlocking1 || p is Waiting1 ||
        p is Locking2) ==> p in rdv().present;
    invariant absent: forall (p: Proc) :: rdv() is Serving && (p is Start || p is Outside || p is Locking1 ||
        p is Testing2 || p is Opening2 || p is Unlocking2 || p is Waiting2) ==> p in rdv().absent;
    invariant adding: forall (e: eAdd) :: inflight e ==> rdv() is Start || e.from in rdv().absent;
    invariant subtracting: forall (e: eSub) :: inflight e ==> e.from in rdv().present;
    invariant counted: forall (e: eDone, p: Proc) :: inflight e && e targets p ==> rdv() is Serving &&
        (p is Adding ==> p in rdv().present) && (p is Subtracting ==> p in rdv().absent);
    // a semaphore counts the processes still to pass it, all of them when it opens
    invariant closed: forall (g: Gate) :: g is Closed ==> g.v == 0 && sizeof(g.waiting) == 0;
    invariant open: forall (g: Gate) :: g is Open ==> g.v == sizeof(g.waiting) && g.v > 0;
    invariant flush1: forall (p: Proc) :: gate1() is Open ==> p in gate1().waiting == chamber1(p);
    invariant flush2: forall (p: Proc) :: gate2() is Open ==> p in gate2().waiting == chamber2(p);
    invariant waiting_procs: forall (g: Gate, m: machine) :: m in g.waiting ==> m is Proc;
    invariant passing1: forall (p: Proc) :: p is Waiting1 && passed(p) ==> !(p in gate1().waiting);
    invariant passing2: forall (p: Proc) :: p is Waiting2 && passed(p) ==> !(p in gate2().waiting);
    // at least one gate is closed
    invariant one_open: gate1() is Closed || gate2() is Closed;
    // the two halves exclude each other, and the gate ahead of a half is closed
    invariant halves: forall (p: Proc, q: Proc) :: early(p) ==> !mid2(q);
    invariant gate1_closed: forall (p: Proc) :: early(p) ==> gate1() is Closed;
    invariant gate2_closed: forall (p: Proc) :: mid2(p) ==> gate2() is Closed;
    // a4: rdv = N and everyone else waits at gate_1; a10: rdv = 0 and everyone else waits at gate_2
    invariant a4: forall (p: Proc, q: Proc) :: p is Opening1 && gate1() is Closed ==> rdv().v == n() &&
        (q != p ==> (q is Unlocking1 || q is Waiting1) && !holding(q));
    invariant a10: forall (p: Proc, q: Proc) :: p is Opening2 && gate2() is Closed ==> rdv().v == 0 &&
        (q != p ==> (q is Unlocking2 || q is Waiting2) && !holding(q));
}
// LockInv: one process in the lock's critical section, and the lock is taken
Theorem LockInv {
    invariant mutex: forall (p: Proc, q: Proc) :: inCS(p) && inCS(q) ==> p == q;
    invariant taken: forall (p: Proc) :: inCS(p) ==> lock() is Held;
}
// BSpec: the spec's b1 is pc_translation's
pure atB1(p: Proc): bool = !atA0(p) && !(gate2() is Open && chamber2(p));
Theorem Refinement {
    invariant inside: forall (p: Proc) :: p in BSpec.inside == atB1(p);
    invariant procs_only: forall (m: machine) :: m in BSpec.inside ==> m is Proc;
}

// Barriers.cfg: INVARIANTS TypeOK LockInv Inv FlushInv, PROPERTY BSpec, for 6 processes; here any number. TypeOK is
// P's typing; Inv and FlushInv are Inv here, with counts as the sets the counter and gates keep; BSpec is the spec.
Proof Barriers_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Inv, LockInv using system, routing, one_at_a_time;
    prove Refinement using system, routing, one_at_a_time, Inv;
}

// Barriers.tla's TLAPS theorems: Typing, LockExclusion (LockInv), Invariant, BarrierExclusion and BarrierExclusion2
// (Inv's halves), FlushInvariant and Spec => B!Spec (Refinement and the spec's asserts)
Proof Barriers_proof {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Inv, LockInv using system, routing, one_at_a_time;
    prove Refinement using system, routing, one_at_a_time, Inv;
}
