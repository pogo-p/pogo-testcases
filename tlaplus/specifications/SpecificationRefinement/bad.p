// bad.tla as P: two threads each add one to a counter that only serves reads and writes, so the increment is two steps
// and an update can be lost. A thread's pc is its P state, "start" Start and Reading, "inc" Writing, "done" Done; its
// tmp is the value it was told. PROPERTY Refinement (abstract.tla) is the spec machine AbstractSpec, which takes
// abstract's step at each write the counter serves and asserts the counter agrees. It fails, as upstream: both threads
// read 0 and write 1.
// verify: machines=3 depth=11 search-timeout=10

event eRead: (from: Thread);
event eValue: (val: int);
event eWrite: (from: Thread, val: int);
event eWritten;
event eStored: (by: Thread, val: int); // told to specs: the counter served by's write

pure counter(): Counter;
init-condition counter() is Counter && forall (c: Counter) :: c == counter(); // one, or the search has more worlds

machine Counter {
    var val: int;
    start state Serving {
        on eRead do (m: (from: Thread)) { send m.from, eValue, (val = val,); }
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
        on eWritten goto Done;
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

Lemma routing {
    invariant the_counter: counter() is Counter;
    invariant read_to: forall (e: eRead, m: machine) :: sent e ==> e.from is Thread && (e targets m ==> m == counter());
    invariant write_to: forall (e: eWrite, m: machine) :: sent e ==>
        e.from is Thread && (e targets m ==> m == counter());
    invariant answers: forall (e: event, m: machine) ::
        sent e && e targets m && (e is eValue || e is eWritten) ==> m is Thread;
}
Lemma one_at_a_time {
    invariant reading: forall (e: eRead) :: inflight e ==> e.from is Reading;
    invariant read: forall (e: eValue, t: Thread) :: inflight e && e targets t ==> t is Reading;
    invariant not_both: forall (e: eRead, f: eValue) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_value: forall (e: eValue, f: eValue, t: Thread) ::
        inflight e && inflight f && e targets t && f targets t ==> e == f;
    invariant writing: forall (e: eWrite) :: inflight e ==> e.from is Writing && !(e.from in AbstractSpec.done);
    invariant written: forall (e: eWritten, t: Thread) :: inflight e && e targets t ==> t is Writing;
    invariant not_both_write: forall (e: eWrite, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_written: forall (e: eWritten, f: eWritten, t: Thread) ::
        inflight e && inflight f && e targets t && f targets t ==> e == f;
    invariant stored: forall (t: Thread) :: t in AbstractSpec.done ==> t is Writing || t is Done;
}
// Mapping: abstract's counter is this one, as long as AbstractSpec's asserts hold
Theorem Refinement {
    invariant mapping: AbstractSpec.counter == counter().val;
}

// bad.cfg: PROPERTY Refinement, which fails (the manifest's "liveness failure" is TLC's name for a broken PROPERTY):
// AbstractSpec's "an update was lost" has a trace, the only thing here not proved.
Proof bad_cfg {
    prove routing, one_at_a_time, Refinement;
}
