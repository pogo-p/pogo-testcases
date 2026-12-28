// Barrier.tla as P: an abstract barrier for any number of processes. TLA's b1, where all processes leave together, is a
// Barrier machine that counts arrivals and, once everyone is in, releases them all at once. A process is at b1 from
// the eArrive it sends (its b0 step) until the barrier takes the last arrival. P differs: a process hears of b1 later,
// and its b0 step follows at once. BarrierProperty, an action property, is a spec watching arrivals and openings.

event eArrive: (p: Proc);
event eRelease;
event eOpen; // b1, told to specs

pure procs(): set[machine]; // ProcSet
pure barrier(): Barrier;
init-condition forall (m: machine) :: m in procs() == (m is Proc);
init-condition barrier() is Barrier;

machine Barrier {
    var arrived: set[machine];
    start state Counting {
        on eArrive do (m: (p: Proc)) {
            var p: machine;
            var told: set[machine];
            arrived += (m.p);
            if (arrived == procs()) { // b1, told before a released process can arrive again
                arrived = default(set[machine]);
                announce eOpen;
                foreach (p in procs())
                    invariant forall new (e: event) :: e is eRelease;
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in told && n is Proc;
                    invariant forall new (e: event) :: forall new (f: event) :: forall (n: machine) ::
                        e targets n && f targets n ==> e == f;
                {
                    if (!(p in told)) { // foreach visits each once; the proof can't name what it visited
                        send p, eRelease;
                        told += (p);
                    }
                }
            }
        }
    }
}
init-condition forall (b: Barrier) :: sizeof(b.arrived) == 0;

machine Proc {
    start state Outside { // b0
        entry { Arrive(); }
    }
    state Inside { // b1, then b0 once released
        on eRelease do { Arrive(); }
    }

    fun Arrive() {
        send barrier(), eArrive, (p = this,);
        goto Inside;
    }
}

// BarrierProperty: [][\A p, q : pc[p] = "b0" /\ pc[q] = "b1" => pc'[q] = "b1"]_vars. Only b1 takes a process out of
// b1, so it may happen only with nobody at b0.
spec BarrierProperty observes eArrive, eOpen {
    var inside: set[machine]; // at b1
    start state Watching {
        on eArrive do (m: (p: Proc)) {
            assert !(m.p in inside), "b0 by a process at b1";
            inside += (m.p);
        }
        on eOpen do {
            assert inside == procs(), "b1 with a process at b0";
            inside = default(set[machine]);
        }
    }
}
init-condition BarrierProperty.inside == default(set[machine]);

Lemma routing {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc);
    invariant the_barrier: barrier() is Barrier;
    invariant arrive: forall (e: eArrive, m: machine) :: sent e ==> e.p is Proc && (e targets m ==> m == barrier());
    invariant release: forall (e: eRelease, m: machine) :: sent e && e targets m ==> m is Proc;
}
// TLA's pc: p is at b1 from its arrival until the barrier takes the last one
pure atB1(p: Proc): bool = p in barrier().arrived || exists (e: eArrive) :: inflight e && e.p == p;
// Each process is in one place: on its way in, counted, or released
Theorem Counted {
    invariant arriving: forall (e: eArrive, f: eRelease) :: inflight e ==> e.p is Inside &&
        !(e.p in barrier().arrived) && !(inflight f && f targets e.p);
    invariant counted: forall (p: Proc, f: eRelease) :: p in barrier().arrived ==> p is Inside &&
        !(inflight f && f targets p);
    invariant one_arrival: forall (e: eArrive, f: eArrive) :: inflight e && inflight f && e.p == f.p ==> e == f;
    invariant one_release: forall (e: eRelease, f: eRelease, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant released: forall (e: eRelease, p: Proc) :: inflight e && e targets p ==> p is Inside;
    invariant outside: forall (p: Proc, e: eRelease, f: eArrive) :: p is Outside ==> !(inflight e && e targets p) &&
        !(inflight f && f.p == p) && !(p in barrier().arrived);
}
// The spec's b1 is TLA's
Theorem Watched {
    invariant inside: forall (p: Proc) :: p in BarrierProperty.inside == atB1(p);
    invariant procs_only: forall (m: machine) :: m in BarrierProperty.inside ==> m is Proc;
}

// Barrier.cfg: INVARIANT TypeOK, PROPERTY BarrierProperty, for 6 processes; here any number. TypeOK is P's typing;
// BarrierProperty is the spec's asserts.
Proof Barrier_cfg {
    prove routing;
    prove Counted using routing;
    prove Watched using routing, Counted;
}

// APBarrier.cfg (Apalache): INVARIANT TypeOK for 6 processes: P's typing, for any number
Proof APBarrier_cfg {
    prove routing;
    prove Counted using routing;
}
