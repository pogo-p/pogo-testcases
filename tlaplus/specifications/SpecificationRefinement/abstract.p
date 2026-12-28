// abstract.tla as P: two threads each add one to a counter, in one step. The counter is a machine serving eInc, TLA's
// Next for the thread that asked; a thread's pc is its P state, "start" Start and Adding, "done" Done. P differs: a
// thread hears of its step in a message after it, so it counts as done from the time the counter served it.

event eInc: (from: Thread);
event eIncremented;

pure counter(): Counter;
pure other(t: Thread): Thread;
init-condition counter() is Counter;
init-condition forall (t: Thread) :: other(t) is Thread && other(t) != t;
init-condition forall (t: Thread, u: Thread) :: t == u || u == other(t); // Threads == 1..2

machine Counter {
    var val: int;
    start state Serving {
        on eInc do (m: (from: Thread)) {
            val = val + 1;
            send m.from, eIncremented;
        }
    }
}
init-condition counter().val == 0;

machine Thread {
    start state Start {
        entry {
            send counter(), eInc, (from = this,);
            goto Adding;
        }
    }
    state Adding {
        on eIncremented goto Done;
    }
    state Done {}
}

Lemma routing {
    invariant the_counter: counter() is Counter;
    invariant others: forall (t: Thread) :: other(t) is Thread && other(t) != t;
    invariant two: forall (t: Thread, u: Thread) :: t == u || u == other(t);
    invariant inc_to: forall (e: eInc, m: machine) :: sent e ==> e.from is Thread && (e targets m ==> m == counter());
    invariant incremented_to: forall (e: eIncremented, m: machine) :: sent e && e targets m ==> m is Thread;
}
Lemma one_at_a_time {
    invariant adding: forall (e: eInc) :: inflight e ==> e.from is Adding;
    invariant added: forall (e: eIncremented, t: Thread) :: inflight e && e targets t ==> t is Adding;
    invariant not_both: forall (e: eInc, f: eIncremented) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_inc: forall (e: eInc, f: eInc) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_incremented: forall (e: eIncremented, f: eIncremented, t: Thread) ::
        inflight e && inflight f && e targets t && f targets t ==> e == f;
}
// the counter served t: TLA's pc[t] = "done"
pure added(t: Thread): bool = t is Done || (exists (e: eIncremented) :: inflight e && e targets t);

// The counter counts the threads done, so no update is lost
Theorem Count {
    invariant none: forall (t: Thread) :: !added(t) && !added(other(t)) ==> counter().val == 0;
    invariant one: forall (t: Thread) :: added(t) && !added(other(t)) ==> counter().val == 1;
    invariant both: forall (t: Thread) :: added(t) && added(other(t)) ==> counter().val == 2;
}

// abstract.cfg: no property upstream (TLC only explores); Count is what the other two specs are to keep.
Proof abstract_cfg {
    prove routing;
    prove one_at_a_time using routing;
    prove Count using routing, one_at_a_time;
}
