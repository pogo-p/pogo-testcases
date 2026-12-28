// Huang.tla (Huang's weight-throwing termination detection) as P: a Proc machine per process, and eWeight messages
// that carry weight. Weights are numerators over one(): the leader starts active with one(), the rest idle with 0.
// An active process steps by eAct, sent to itself: it sends half its weight to any process (only an even weight,
// as Huang.cfg bounds denominators), or goes idle, and a process but the leader hands its weight back then. A
// message adds its weight to its receiver and wakes it, but for the leader, which once idle stays so. The leader
// has detected termination once idle with all the weight. Processes announce their state for PTst.

event eAct;
event eWeight: (w: int);
event eState: (n: Proc, active: bool, weight: int, out: int, got: int); // weight sent or got in the step
event eDetected;

pure leader(): Proc;
pure procs(): set[Proc];
pure one(): int;
init-condition leader() is Proc && one() > 0;
init-condition forall (p: Proc) :: p in procs();
init-condition !(default(Proc) in procs());

machine Proc {
    var active: bool;
    var weight: int;

    start state Start {
        entry {
            active = this == leader();
            weight = 0;
            if (active) {
                weight = one();
                send this, eAct;
            }
            goto Running;
        }
    }
    state Running {
        on eAct do {
            var q: Proc;
            if (weight % 2 == 0 && $) { // SendMsg
                q = choose(procs());
                weight = weight / 2;
                announce eState, (n = this, active = true, weight = weight, out = weight, got = 0);
                send q, eWeight, (w = weight,);
                send this, eAct;
            } else if (this == leader()) { // IdleLdr
                active = false;
                Tell(0, 0);
            } else { // Idle
                active = false;
                announce eState, (n = this, active = false, weight = 0, out = weight, got = 0);
                send leader(), eWeight, (w = weight,);
                weight = 0;
            }
        }
        on eWeight do (m: (w: int)) { // RcvMsg, RcvLdr
            weight = weight + m.w;
            if (this != leader() && !active) {
                active = true;
                send this, eAct;
            }
            Tell(0, m.w);
        }
    }

    fun Tell(out: int, got: int) {
        announce eState, (n = this, active = active, weight = weight, out = out, got = got);
        if (this == leader() && !active && weight == one()) {
            announce eDetected;
        }
    }
}

Lemma setup {
    invariant leader_proc: leader() is Proc && one() > 0;
    invariant all: forall (p: Proc) :: p in procs();
    invariant no_null: !(default(Proc) in procs());
}
// Weights are positive where they matter: on an active process, and in every message
Theorem Weights {
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant acting: forall (e: eAct, p: Proc) :: inflight e && e targets p ==> !(p is Start) && p.active;
    invariant one_act: forall (e: eAct, f: eAct, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    // an active process has its one eAct coming
    invariant woken: forall (p: Proc) :: !(p is Start) && p.active ==> exists (e: eAct) :: inflight e && e targets p;
    invariant weight_to: forall (e: eWeight, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant in_flight: forall (e: eWeight) :: sent e ==> e.w > 0;
    invariant weights: forall (p: Proc) :: !(p is Start) ==> p.weight >= 0 && (p.active ==> p.weight > 0);
    invariant leader_weight: forall (p: Proc) :: !(p is Start) && p == leader() ==> p.weight > 0;
}

// Huang.cfg: INVARIANT TypeOK, PROPERTIES Safe and Live, for a leader and four processes, denominators up to 8.
// TypeOK's weights summing to One is a sum over processes and messages, which a first-order proof can't state, and
// Safe rests on it; PTst's specs check those and Live. Weights is what is proved.
Proof Huang_cfg {
    prove setup;
    prove Weights using setup;
}
