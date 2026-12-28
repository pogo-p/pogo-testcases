// bcastByz.tla as P: Srikanth and Toueg's reliable broadcast with Byzantine faults (Figure 7). A Proc machine is a
// correct process, Byz a faulty one; the network between them is P's. TLA's pc: V0 and V1 are the Start state with
// init(p) false or true (whether the broadcaster's INIT reached p), SE Echoed, AC Accepted. TLA's rcvd is the senders p
// heard from; its step that receives any subset of the messages is one eEcho at a time here, the thresholds tested at
// each. Cardinalities are stated as what N > 3T and F <= T give: atLeastT1(s) is |s| >= N - 2T (so s holds a correct
// process), atLeastNT(s) is |s| >= N - T (s holds N - 2T correct ones), for any N, T and F that meet them.
// P differs: a faulty process sends eEcho to whoever it likes, when it likes; an accepted process stops listening.

event eEcho: (from: machine);
event eInit: (p: Proc);   // a process's own first step
event eFault;             // a faulty process's next step
event eAccept: (p: Proc); // told to specs

pure procs(): set[machine]; // every process, faulty ones too
pure init(p: Proc): bool;
pure atLeastT1(s: set[machine]): bool;
pure atLeastNT(s: set[machine]): bool;
init-condition forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
init-condition forall (s: set[machine]) :: atLeastT1(s) ==> exists (p: Proc) :: p in s;
init-condition forall (s: set[machine]) :: atLeastNT(s) ==> atLeastT1(s);
// for progress: the N - F correct processes are N - T, and the correct ones among N - T are N - 2T
init-condition forall (s: set[machine]) :: (forall (p: Proc) :: p in s) ==> atLeastNT(s);
init-condition forall (s: set[machine], r: set[machine]) ::
    atLeastNT(s) && (forall (p: Proc) :: p in s ==> p in r) ==> atLeastT1(r);

machine Proc {
    var heard: set[machine];

    start state Start {
        entry { send this, eInit, (p = this,); }
        on eInit do {
            if (init(this)) { // UponV1
                Echo();
                goto Echoed;
            }
        }
        on eEcho do (m: (from: machine)) {
            heard += (m.from);
            if (atLeastNT(heard)) { // UponAcceptNotSentBefore
                Echo();
                Accept();
            } else if (atLeastT1(heard)) { // UponNonFaulty
                Echo();
                goto Echoed;
            }
        }
    }
    state Echoed {
        ignore eInit;
        on eEcho do (m: (from: machine)) {
            heard += (m.from);
            if (atLeastNT(heard)) { // UponAcceptSentBefore
                Accept();
            }
        }
    }
    state Accepted { ignore eInit, eEcho; }

    fun Accept() {
        announce eAccept, (p = this,);
        goto Accepted;
    }
    fun Echo() {
        var p: machine;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eEcho;
            invariant forall new (e: eEcho) :: e.from == this;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
        {
            send p, eEcho, (from = this,);
        }
    }
}
init-condition forall (p: Proc) :: p.heard == default(set[machine]);

machine Byz {
    start state Lying {
        entry { send this, eFault; }
        on eFault do {
            send choose(procs()), eEcho, (from = this,);
            if ($) { // or it falls silent
                send this, eFault;
            }
        }
        ignore eEcho;
    }
}

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc || m is Byz);
    invariant t1_correct: forall (s: set[machine]) :: atLeastT1(s) ==> exists (p: Proc) :: p in s;
    invariant nt_is_t1: forall (s: set[machine]) :: atLeastNT(s) ==> atLeastT1(s);
    invariant echo_to: forall (e: eEcho, m: machine) :: sent e && e targets m ==> m in procs();
    invariant init_to: forall (e: eInit, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant fault_to: forall (e: eFault, m: machine) :: sent e && e targets m ==> m is Byz;
    invariant echo_from: forall (e: eEcho) :: sent e ==> e.from in procs();
    invariant heard_procs: forall (p: Proc, m: machine) :: m in p.heard ==> m in procs();
}
// An echo in a correct process's name is one it sent: it has echoed
Theorem TypeOK {
    invariant echo_real: forall (e: eEcho, p: Proc) :: sent e && e.from == p ==> !(p is Start);
    invariant heard_real: forall (p: Proc, q: Proc) :: q in p.heard ==> !(q is Start);
}
// UnforgLtl: if no correct process got INIT, none ever accepts (nor echoes). Unforg of SpecNoBcast is its special case.
Theorem Unforg {
    invariant unforgeable: (forall (p: Proc) :: !init(p)) ==> forall (p: Proc) :: p is Start;
    invariant unforg: (forall (p: Proc) :: !init(p)) ==> forall (p: Proc) :: !(p is Accepted);
}

// bcastByz.cfg: INVARIANTS TypeOK FCConstraints, PROPERTIES CorrLtl RelayLtl UnforgLtl, for N = 4, T = F = 1; here any.
// FCConstraints is the thresholds' meaning, above. Not proved: CorrLtl and RelayLtl (<>); PTst/bcastByz.p checks them.
Proof bcastByz_cfg {
    prove system;
    prove TypeOK using system;
    prove Unforg using system, TypeOK;
}

// bcastByzNoBcast.cfg: INVARIANTS TypeOK FCConstraints Unforg from InitNoBcast (N = 10, T = 3, F = 2): init is false
// everywhere, the case Unforg's premise picks. Its PROPERTIES CorrLtl and RelayLtl are liveness, as above.
Proof bcastByzNoBcast_cfg {
    prove system;
    prove TypeOK using system;
    prove Unforg using system, TypeOK;
}

// bcastByz.tla's TLAPS theorems: the cardinality facts behind system, and Unforgeability (Unforg, and UnforgLtl)
Proof bcastByz_proof {
    prove system;
    prove TypeOK using system;
    prove Unforg using system, TypeOK;
}
