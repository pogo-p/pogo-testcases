// aba_asyn_byz.cfg's world: N = 4, T = F = 1. Any of the 3 correct processes propose 1
// check: worlds=40
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); new Byz(); }
    }
}

// Corr_Ltl: if every correct process proposes 1, some process accepts. Unforg_Ltl: if none does, none accepts.
spec Correctness observes eProposed, eAccepted {
    var ones: set[machine];
    start state Waiting {
        on eProposed do (m: (p: Proc)) {
            if (one(m.p)) {
                ones += (m.p);
            }
            if (ones == correct()) {
                goto Broadcast;
            }
        }
        on eAccepted do { assert sizeof(ones) > 0, "accepted what nobody proposed"; }
    }
    hot state Broadcast {
        on eAccepted goto Delivered;
        ignore eProposed;
    }
    state Delivered { ignore eProposed, eAccepted; }
}

// Agreement_Ltl: once a correct process accepts, every correct one does
spec Agreement observes eAccepted {
    var accepted: set[machine];
    start state Quiet {
        on eAccepted do (m: (p: Proc)) { Accept(m.p); }
    }
    hot state Relaying {
        on eAccepted do (m: (p: Proc)) { Accept(m.p); }
    }
    state Relayed { }

    fun Accept(p: Proc) {
        accepted += (p);
        if (accepted == correct()) {
            goto Relayed;
        }
        goto Relaying;
    }
}

test tcAbaAsynByz [main=Main]: assert Correctness, Agreement in { Main, Proc, Byz };
