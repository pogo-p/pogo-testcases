// c1cs.cfg's world with a process less (3, TLC's 4) and one of 2, small enough to search: two values, any proposals,
// faulty processes and sets of N - T and N - 2T that meet the facts
// check: ints=0..1 schedules=1000
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}
machine Pair {
    start state Init {
        entry { new Proc(); new Proc(); }
    }
}

// Validity and Agreement
spec Decisions observes eDecided, eCalling {
    var decisions: set[int];
    var called: set[int];
    start state Watching {
        on eDecided do (m: (p: Proc, v: int)) {
            var q: machine;
            var proposed: bool;
            decisions += (m.v);
            assert sizeof(decisions) == 1, "two decisions";
            foreach (q in procs()) {
                proposed = proposed || proposal(q as Proc) == m.v;
            }
            assert proposed, "decided what nobody proposed";
            Agree();
        }
        on eCalling do (m: (p: Proc, v: int)) {
            called += (m.v);
            Agree();
        }
    }

    fun Agree() {
        var x: int;
        foreach (x in called) {
            assert sizeof(decisions) == 0 || x in decisions, "called with another value than decided";
        }
    }
}

// Termination: every correct process ends deciding or calling the underlying consensus
spec Termination observes eProposed, eDecided, eCalling {
    var done: set[machine];
    start state Quiet {
        on eProposed goto Voting;
    }
    hot state Voting {
        ignore eProposed;
        on eDecided do (m: (p: Proc, v: int)) { Done(m.p); }
        on eCalling do (m: (p: Proc, v: int)) { Done(m.p); }
    }
    state Ended { ignore eProposed, eDecided, eCalling; }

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

test tcC1cs [main=Main]: assert Decisions, Termination in { Main, Proc };
test tcC1csPair [main=Pair]: assert Decisions, Termination in { Pair, Proc };
