// bcastFolklore.cfg's world with a process less (3, TLC's 4): any of them told of the broadcast, any but one faulty
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}

// CorrLtl: if every process got INIT, some process accepts. Counts on a correct one, as TLA's Corr does.
spec Correctness observes eInit, eAccept {
    start state Waiting {
        on eInit do {
            if (allInit()) {
                goto Broadcast;
            }
        }
        ignore eAccept;
    }
    hot state Broadcast {
        on eAccept goto Delivered;
        ignore eInit;
    }
    state Delivered { ignore eInit, eAccept; }

    fun allInit(): bool {
        var m: machine;
        foreach (m in procs()) {
            if (!init(m as Proc)) {
                return false;
            }
        }
        return true;
    }
}

// RelayLtl, and ReliableChan as far as it is seen: once a process accepts, every correct process does
spec Relay observes eAccept {
    var accepted: set[machine];
    start state Quiet {
        on eAccept do (m: (p: Proc)) { Accept(m.p); }
    }
    hot state Relaying {
        on eAccept do (m: (p: Proc)) { Accept(m.p); }
    }
    state Relayed {
        on eAccept do (m: (p: Proc)) { accepted += (m.p); }
    }

    fun Accept(p: Proc) {
        var m: machine;
        accepted += (p);
        foreach (m in procs()) {
            if (!faulty(m as Proc) && !(m in accepted)) {
                goto Relaying;
            }
        }
        goto Relayed;
    }
}

// Unforgeability, and a crashed process takes no step
spec Safety observes eAccept, eCrashed {
    var crashed: set[machine];
    start state Watching {
        on eAccept do (m: (p: Proc)) {
            var q: machine;
            var told: bool;
            assert !(m.p in crashed), "a crashed process accepted";
            foreach (q in procs()) {
                told = told || init(q as Proc);
            }
            assert told, "accepted without a broadcast";
        }
        on eCrashed do (m: (p: Proc)) { crashed += (m.p); }
    }
}

test tcBcastFolklore [main=Main]: assert Correctness, Relay, Safety in { Main, Proc };
