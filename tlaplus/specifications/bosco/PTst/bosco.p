// bosco.cfg's world (N = 4, T = F = 1: 3 correct processes and a faulty one), with 300 of its many threshold tables,
// and one with a correct process less, with all 249: any proposals, and votes by the faulty process. Both sampled.
// check: schedules=1000 worlds=300
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); new Byz(); }
    }
}
machine Pair {
    start state Init {
        entry { new Proc(); new Proc(); new Byz(); }
    }
}

// Lemma3 and Lemma4, and OneStep0 and OneStep1 where N > 7T
spec Choices observes eDecided, eCalling {
    var decided: set[tValue];
    var called: set[tValue];
    start state Watching {
        on eDecided do (m: (p: Proc, v: tValue)) {
            decided += (m.v);
            assert sizeof(decided) == 1, "two decisions";
            assert !fast() || !unanimous() || m.v == proposal(m.p), "decided another value than everyone's";
            Agree();
        }
        on eCalling do (m: (p: Proc, v: tValue)) {
            called += (m.v);
            assert !fast() || !unanimous(), "the same proposals, yet no decision in one step";
            Agree();
        }
    }

    fun Agree() {
        var v: tValue;
        foreach (v in called) {
            assert sizeof(decided) == 0 || v in decided, "called with another value than decided";
        }
    }
    // every correct process proposes the same
    fun unanimous(): bool {
        var m: machine;
        var proposed: set[tValue];
        foreach (m in correct()) {
            proposed += (proposal(m as Proc));
        }
        return sizeof(proposed) == 1;
    }
}

test tcBosco [main=Main]: assert Choices in { Main, Proc, Byz };
test tcBoscoPair [main=Pair]: assert Choices in { Pair, Proc, Byz };
