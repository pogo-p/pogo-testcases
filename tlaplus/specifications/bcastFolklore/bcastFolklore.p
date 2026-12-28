// bcastFolklore.tla as P: Chandra and Toueg's reliable broadcast by message diffusion (Figure 4). A Proc machine is a
// process: told of the broadcast, or hearing its first ECHO, it accepts and sends ECHO to everyone. TLA's pc: V0 and V1
// are the Start state with init(p) false or true (whether the broadcaster's INIT reached p), AC Accepted, CR Crashed.
// TLA's sent is the eEcho events sent, rcvd the ones a process consumed; its step that receives any subset of the
// messages is one eEcho at a time here. Crashes are clean, as in TLA: between two steps, never halfway an ECHO to
// all. faulty(p) says p may crash (TLA's Corr is who hasn't yet); N > 2T and at most F crashes are only what leaves a
// correct process, as the algorithm stands any number of crashes.

event eEcho: (from: Proc);
event eInit;                // a process's own first step
event eCrash;               // a faulty process's crash
event eAccept: (p: Proc);   // told to specs
event eCrashed: (p: Proc);

pure procs(): set[machine]; // every process, faulty ones too
pure init(p: Proc): bool;
pure faulty(p: Proc): bool;
init-condition forall (m: machine) :: m in procs() == m is Proc;
init-condition exists (p: Proc) :: !faulty(p); // for progress: N > F

machine Proc {
    start state Start {
        entry {
            send this, eInit;
            if (faulty(this) && $) {
                send this, eCrash;
            }
        }
        on eInit do {
            if (init(this)) { // UponV1
                Accept();
            }
        }
        on eEcho do { Accept(); } // UponAccept
        on eCrash do { Crash(); }
    }
    state Accepted {
        ignore eInit, eEcho;
        on eCrash do { Crash(); }
    }
    state Crashed { ignore eInit, eEcho; }

    fun Accept() {
        var p: machine;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eEcho;
            invariant forall new (e: eEcho) :: e.from == this;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
        {
            send p, eEcho, (from = this,);
        }
        announce eAccept, (p = this,);
        goto Accepted;
    }
    fun Crash() {
        announce eCrashed, (p = this,);
        goto Crashed;
    }
}

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eEcho || e is eInit || e is eCrash) ==> m is Proc;
    invariant crash_faulty: forall (e: eCrash, p: Proc) :: sent e && e targets p ==> faulty(p);
}
// TypeOK: P's typing, and what its counters stand for: an ECHO is from a process that accepted (and may have crashed
// since), and only faulty processes crash
Theorem TypeOK {
    invariant echo_real: forall (e: eEcho) :: sent e ==> e.from is Accepted || e.from is Crashed;
    invariant crashes: forall (p: Proc) :: p is Crashed ==> faulty(p);
}
// UnforgLtl: if no process got INIT, none ever accepts. Unforg of SpecNoBcast is the same claim.
Theorem Unforg {
    invariant unforg: (forall (p: Proc) :: !init(p)) ==> forall (p: Proc) :: !(p is Accepted);
    invariant silent: (forall (p: Proc) :: !init(p)) ==> forall (e: eEcho) :: !sent e;
}

// bcastFolklore.cfg: INVARIANTS TypeOK, PROPERTIES UnforgLtl CorrLtl RelayLtl ReliableChan, for N = 4, T = F = 1; here
// any. Not proved: CorrLtl, RelayLtl and ReliableChan (<>); PTst/bcastFolklore.p checks them.
Proof bcastFolklore_cfg {
    prove system;
    prove TypeOK using system;
    prove Unforg using system;
}

// APbcastFolklore.cfg (Apalache): INVARIANT TypeOK
Proof APbcastFolklore_cfg {
    prove system;
    prove TypeOK using system;
}
