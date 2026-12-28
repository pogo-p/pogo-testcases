// bcastByz.cfg's world: N = 4, T = F = 1. Any of the 3 correct processes got INIT; none is bcastByzNoBcast.cfg's case
// check: worlds=20
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); new Byz(); }
    }
}

// CorrLtl: if every correct process got INIT, every correct one accepts. UnforgLtl: if none did, none accepts
spec Correctness observes eInit, eAccept {
    var told: int;
    var accepted: int;
    start state Waiting {
        on eInit do (m: (p: Proc)) {
            if (init(m.p)) {
                told = told + 1;
            }
            if (told == 3) {
                goto Broadcast;
            }
        }
        on eAccept do {
            assert told > 0, "accepted without a broadcast";
            accepted = accepted + 1;
        }
    }
    hot state Broadcast {
        on eAccept do {
            accepted = accepted + 1;
            if (accepted == 3) {
                goto Delivered;
            }
        }
    }
    state Delivered { }
}

// RelayLtl: once a correct process accepts, every correct one does
spec Relay observes eAccept {
    var accepted: int;
    start state Quiet {
        on eAccept do {
            accepted = 1;
            goto Relaying;
        }
    }
    hot state Relaying {
        on eAccept do {
            accepted = accepted + 1;
            if (accepted == 3) {
                goto Relayed;
            }
        }
    }
    state Relayed { }
}

test tcBcastByz [main=Main]: assert Correctness, Relay in { Main, Proc, Byz };
