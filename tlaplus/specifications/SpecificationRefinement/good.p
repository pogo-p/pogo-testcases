// good.tla as P: bad.p with a lock, so no update is lost. The lock and the counter are machines; a thread's pc is its P
// state, "start" Start and Acquiring, "inc" Reading and Writing, "done" Done; its tmp is the value it was told. Both
// refinements are spec machines told of each read and write the counter serves: AbstractSpec takes abstract.tla's step
// at each write, BadSpec bad.tla's steps at both, and each asserts the step is one it allows. Any number of threads,
// where TLA has 2. P differs: TLA takes the lock and reads the counter in one step, and writes it and gives the lock
// back in one; here they are messages to two machines, so the lock is Held from before the read to after the write.

event eAcquire: (from: Thread);
event eGranted;
event eRelease;
event eRead: (from: Thread);
event eValue: (val: int);
event eWrite: (from: Thread, val: int);
event eWritten;
event eLoaded: (by: Thread, val: int); // told to specs: the counter served by's read
event eStored: (by: Thread, val: int); // and its write

pure counter(): Counter;
pure lock(): Lock;
init-condition counter() is Counter && lock() is Lock;

machine Lock {
    start state Free {
        on eAcquire do (m: (from: Thread)) { // AcquireLock
            send m.from, eGranted;
            goto Held;
        }
    }
    state Held {
        defer eAcquire;
        on eRelease goto Free; // ReleaseLock
    }
}

machine Counter {
    var val: int;
    start state Serving {
        on eRead do (m: (from: Thread)) {
            announce eLoaded, (by = m.from, val = val);
            send m.from, eValue, (val = val,);
        }
        on eWrite do (m: (from: Thread, val: int)) {
            val = m.val;
            announce eStored, (by = m.from, val = m.val);
            send m.from, eWritten;
        }
    }
}
init-condition counter().val == 0;

machine Thread {
    start state Start {
        entry {
            send lock(), eAcquire, (from = this,);
            goto Acquiring;
        }
    }
    state Acquiring {
        on eGranted do {
            send counter(), eRead, (from = this,);
            goto Reading;
        }
    }
    state Reading { // GetCounter
        on eValue do (m: (val: int)) {
            send counter(), eWrite, (from = this, val = m.val + 1);
            goto Writing;
        }
    }
    state Writing { // IncCounter
        on eWritten do {
            send lock(), eRelease;
            goto Done;
        }
    }
    state Done {}
}

// abstract.tla: a step takes a thread not done yet to done and adds one to the counter
spec AbstractSpec observes eStored {
    var counter: int;
    var done: set[Thread];
    start state Watching {
        on eStored do (m: (by: Thread, val: int)) {
            assert !(m.by in done), "a thread added twice";
            assert m.val == counter + 1, "an update was lost";
            done += (m.by);
            counter = counter + 1;
        }
    }
}
init-condition AbstractSpec.counter == 0 && AbstractSpec.done == default(set[Thread]);

// bad.tla: a thread reads the counter into its tmp, start to inc, then stores tmp + 1, inc to done
spec BadSpec observes eLoaded, eStored {
    var counter: int;
    var tmp: map[Thread, int]; // of the threads past start
    var done: set[Thread];
    start state Watching {
        on eLoaded do (m: (by: Thread, val: int)) {
            assert !(m.by in tmp), "a thread read twice";
            assert m.val == counter, "read a value the counter doesn't have";
            tmp[m.by] = m.val;
        }
        on eStored do (m: (by: Thread, val: int)) {
            assert m.by in tmp && !(m.by in done), "stored out of turn";
            assert m.val == tmp[m.by] + 1, "stored something else than tmp + 1";
            done += (m.by);
            counter = m.val;
        }
    }
}
init-condition BadSpec.counter == 0 && BadSpec.tmp == default(map[Thread, int]) && BadSpec.done == default(set[Thread]);

Lemma routing {
    invariant constants: counter() is Counter && lock() is Lock;
    invariant acquire_to: forall (e: eAcquire, m: machine) :: sent e ==>
        e.from is Thread && (e targets m ==> m == lock());
    invariant release_to: forall (e: eRelease, m: machine) :: sent e && e targets m ==> m == lock();
    invariant read_to: forall (e: eRead, m: machine) :: sent e ==> e.from is Thread && (e targets m ==> m == counter());
    invariant write_to: forall (e: eWrite, m: machine) :: sent e ==>
        e.from is Thread && (e targets m ==> m == counter());
    invariant answers: forall (e: event, m: machine) ::
        sent e && e targets m && (e is eGranted || e is eValue || e is eWritten) ==> m is Thread;
}
// A request or an answer is the one its thread's state waits for, and one at most
Lemma one_at_a_time {
    invariant acquiring: forall (e: eAcquire) :: inflight e ==> e.from is Acquiring;
    invariant granted: forall (e: eGranted, t: Thread) :: inflight e && e targets t ==> t is Acquiring;
    invariant not_both: forall (e: eAcquire, f: eGranted) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_acquire: forall (e: eAcquire, f: eAcquire) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant reading: forall (e: eRead) :: inflight e ==> e.from is Reading;
    invariant value: forall (e: eValue, t: Thread) :: inflight e && e targets t ==> t is Reading;
    invariant writing: forall (e: eWrite) :: inflight e ==> e.from is Writing;
    invariant written: forall (e: eWritten, t: Thread) :: inflight e && e targets t ==> t is Writing;
}
// t is between taking the lock and giving it back: TLA's pc[t] = "inc"
pure inside(t: Thread): bool = t is Reading || t is Writing;

// good_proof.tla's Inv: the lock is taken exactly while one thread is inside, or hears of the grant, or gives it back
Theorem Token {
    invariant granted_held: forall (e: eGranted) :: inflight e ==> lock() is Held;
    invariant inside_held: forall (t: Thread) :: inside(t) ==> lock() is Held;
    invariant release_held: forall (e: eRelease) :: inflight e ==> lock() is Held;
    invariant one_grant: forall (e: eGranted, f: eGranted) :: inflight e && inflight f ==> e == f;
    invariant one_release: forall (e: eRelease, f: eRelease) :: inflight e && inflight f ==> e == f;
    invariant grant_or_release: forall (e: eGranted, f: eRelease) :: !(inflight e && inflight f);
    invariant grant_or_inside: forall (e: eGranted, t: Thread) :: !(inflight e && inside(t));
    invariant release_or_inside: forall (e: eRelease, t: Thread) :: !(inflight e && inside(t));
    invariant mutex: forall (t: Thread, u: Thread) :: inside(t) && inside(u) ==> t == u;
}
// Only one thread is inside, so it has one message on its way
Lemma one_inside {
    invariant one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f ==> e == f;
    invariant one_value: forall (e: eValue, f: eValue) :: inflight e && inflight f ==> e == f;
    invariant read_or_value: forall (e: eRead, f: eValue) :: !(inflight e && inflight f);
    invariant one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f ==> e == f;
    invariant one_written: forall (e: eWritten, f: eWritten) :: inflight e && inflight f ==> e == f;
    invariant write_or_written: forall (e: eWrite, f: eWritten) :: !(inflight e && inflight f);
}
// The specs' state is this one's: the counters agree, and what a thread inside was told is the counter still
Theorem Refinement {
    invariant mapping: AbstractSpec.counter == counter().val;
    invariant fresh: forall (t: Thread) :: t is Start || t is Acquiring ==> !(t in BadSpec.tmp);
    invariant fresh_read: forall (e: eRead) :: inflight e ==> !(e.from in BadSpec.tmp);
    invariant not_done: forall (t: Thread) :: t is Start || t is Acquiring || t is Reading ==>
        !(t in AbstractSpec.done) && !(t in BadSpec.done);
    invariant told: forall (e: eValue, t: Thread) :: inflight e && e targets t ==>
        e.val == counter().val && t in BadSpec.tmp && BadSpec.tmp[t] == e.val;
    invariant to_store: forall (e: eWrite) :: inflight e ==> e.val == counter().val + 1 && e.from in BadSpec.tmp &&
        e.val == BadSpec.tmp[e.from] + 1 && !(e.from in AbstractSpec.done) && !(e.from in BadSpec.done);
}
Theorem RefinesBad {
    invariant bad_mapping: BadSpec.counter == counter().val;
}

// good.cfg: PROPERTIES Refinement RefinesBad
Proof good_cfg {
    // one command: the specs' asserts are checked in each, and hold only with all of these
    prove routing, one_at_a_time, Token, one_inside, Refinement, RefinesBad;
}

// good_proof.tla: TypeAndInv (Token, and Refinement's told), ImplementsAbstract and ImplementsBad
Proof good_proof {
    // one command: the specs' asserts are checked in each, and hold only with all of these
    prove routing, one_at_a_time, Token, one_inside, Refinement, RefinesBad;
}
