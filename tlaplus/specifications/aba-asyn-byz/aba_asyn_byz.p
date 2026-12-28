// aba_asyn_byz.tla as P: Bracha and Toueg's asynchronous Byzantine broadcast (Figure 3). A Proc machine is a correct
// process, Byz a faulty one. TLA's pc: V0 and V1 are Idle, with one(p) for a process that proposes 1, EC Echoed, RD Ready,
// AC Accepted. TLA's counters of ECHO and READY messages received are the sets of processes p heard one from, and its
// guards are predicates on them, for any N > 3T and F <= T: enoughEchoes(s) is |s| >= (N + T + 2) / 2, someReady(s)
// |s| >= T + 1 and enoughReady(s) |s| >= 2T + 1. A process broadcasts as it enters a state, and moves on as soon as it
// can. P differs: who is faulty is fixed, where in TLA up to F processes turn so; a faulty process sends each process an
// ECHO, a READY, both or none; and an accepted process stops listening.

event eEcho: (from: machine);
event eReady: (from: machine);
event eProposed: (p: Proc); // told to specs
event eAccepted: (p: Proc);

pure procs(): set[machine]; // every process, faulty ones too
pure correct(): set[machine];
pure one(p: Proc): bool;
pure enoughEchoes(s: set[machine]): bool;
pure someReady(s: set[machine]): bool;
pure enoughReady(s: set[machine]): bool;
pure correctIn(s: set[machine], r: set[machine]): bool = forall (p: Proc) :: p in s ==> p in r;
init-condition forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
init-condition forall (m: machine) :: m in correct() == m is Proc;
// each holds a correct process
init-condition forall (s: set[machine]) :: enoughEchoes(s) || someReady(s) ==> exists (p: Proc) :: p in s;
init-condition forall (s: set[machine]) :: enoughReady(s) ==> someReady(s);
// for progress: the correct processes are enough, and those among 2T + 1 are T + 1
init-condition forall (s: set[machine]) :: correctIn(correct(), s) ==> enoughEchoes(s) && enoughReady(s);
init-condition forall (s: set[machine], r: set[machine]) :: enoughReady(s) && correctIn(s, r) ==> someReady(r);

machine Proc {
    var echoes: set[machine];
    var readies: set[machine];

    start state Idle {
        entry {
            announce eProposed, (p = this,);
            if (one(this)) {
                goto Echoed;
            }
        }
        on eEcho do (m: (from: machine)) {
            echoes += (m.from);
            if (pushed()) {
                goto Echoed;
            }
        }
        on eReady do (m: (from: machine)) {
            readies += (m.from);
            if (pushed()) {
                goto Echoed;
            }
        }
    }
    state Echoed {
        entry { // SendEcho
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eEcho;
                invariant forall new (e: eEcho) :: e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                send p, eEcho, (from = this,);
            }
            if (pushed()) {
                goto Ready;
            }
        }
        on eEcho do (m: (from: machine)) {
            echoes += (m.from);
            if (pushed()) {
                goto Ready;
            }
        }
        on eReady do (m: (from: machine)) {
            readies += (m.from);
            if (pushed()) {
                goto Ready;
            }
        }
    }
    state Ready {
        entry { // SendReady
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eReady;
                invariant forall new (e: eReady) :: e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                send p, eReady, (from = this,);
            }
            Decide();
        }
        ignore eEcho;
        on eReady do (m: (from: machine)) {
            readies += (m.from);
            Decide();
        }
    }
    state Accepted {
        entry { announce eAccepted, (p = this,); }
        ignore eEcho, eReady;
    }

    fun pushed(): bool { return enoughEchoes(echoes) || someReady(readies); }
    fun Decide() {
        if (enoughReady(readies)) {
            goto Accepted;
        }
    }
}
init-condition forall (p: Proc) :: p.echoes == default(set[machine]) && p.readies == default(set[machine]);

machine Byz {
    start state Lying {
        entry {
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eEcho || e is eReady;
                invariant forall new (e: eEcho) :: e.from == this;
                invariant forall new (e: eReady) :: e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                if ($) {
                    send p, eEcho, (from = this,);
                }
                if ($) {
                    send p, eReady, (from = this,);
                }
            }
        }
        ignore eEcho, eReady;
    }
}

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
    invariant one_correct: forall (s: set[machine]) :: enoughEchoes(s) || someReady(s) ==> exists (p: Proc) :: p in s;
    invariant ready_grows: forall (s: set[machine]) :: enoughReady(s) ==> someReady(s);
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m && (e is eEcho || e is eReady) ==>
        m in procs();
}
// TypeOK: P's typing, and what its counters stand for: a message from a correct process is one it sent in its state
Theorem TypeOK {
    invariant echo_real: forall (e: eEcho, p: Proc) :: sent e && e.from == p ==> !(p is Idle);
    invariant ready_real: forall (e: eReady, p: Proc) :: sent e && e.from == p ==> p is Ready || p is Accepted;
    invariant echoes_real: forall (p: Proc, q: Proc) :: q in p.echoes ==> !(q is Idle);
    invariant readies_real: forall (p: Proc, q: Proc) :: q in p.readies ==> q is Ready || q is Accepted;
}
// Unforg_Ltl: if every correct process proposes 0, none accepts, nor even sends a message
Theorem Unforg {
    invariant silent: (forall (p: Proc) :: !one(p)) ==> forall (p: Proc) :: p is Idle;
    invariant unforg: (forall (p: Proc) :: !one(p)) ==> forall (p: Proc) :: !(p is Accepted);
}

// aba_asyn_byz.cfg: INVARIANTS TypeOK, PROPERTIES Unforg_Ltl Corr_Ltl Agreement_Ltl, for N = 4, T = F = 1; here any. Not
// proved: Corr_Ltl and Agreement_Ltl (<>); PTst/aba_asyn_byz.p checks them.
Proof aba_asyn_byz_cfg {
    prove system;
    prove TypeOK using system;
    prove Unforg using system, TypeOK;
}
