// cf1s_folklore.cfg's world with a process less (3, TLC's 4): any proposals, faulty processes and sets of N - T that
// meet the facts
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}

// OneStep0_Ltl and OneStep1_Ltl, and agreement
spec Decisions observes eDecided, eCalling {
    var decided: set[tValue];
    start state Watching {
        on eDecided do (m: (p: Proc, v: tValue)) {
            decided += (m.v);
            assert sizeof(decided) == 1, "two decisions";
            assert !unanimous() || m.v == proposal(m.p), "decided what nobody proposed";
        }
        on eCalling do { assert !unanimous(), "the same proposals, yet no decision in one step"; }
    }

    fun unanimous(): bool {
        var m: machine;
        var proposed: set[tValue];
        foreach (m in procs()) {
            proposed += (proposal(m as Proc));
        }
        return sizeof(proposed) == 1;
    }
}

// Every correct process ends deciding or calling the underlying consensus
spec Progress observes eVote, eDecided, eCalling {
    var done: set[machine];
    start state Quiet {
        on eVote goto Voting;
    }
    hot state Voting {
        ignore eVote;
        on eDecided do (m: (p: Proc, v: tValue)) { Done(m.p); }
        on eCalling do (m: (p: Proc)) { Done(m.p); }
    }
    state Ended {
        ignore eVote, eDecided, eCalling;
    }

    fun Done(p: Proc) {
        var m: machine;
        done += (p);
        foreach (m in procs()) {
            if (!faulty(m as Proc) && !(m in done)) {
                return;
            }
        }
        goto Ended;
    }
}

test tcCf1sFolklore [main=Main]: assert Decisions, Progress in { Main, Proc };
