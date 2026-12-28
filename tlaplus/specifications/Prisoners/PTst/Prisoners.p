// Prisoners.cfg's world (the counter and three others) and the smallest (the counter and one other), A and B either
// way at the start
// check: max-steps=60 schedules=10000
// not reached, not counted: Room.Start on eCount, eVisit defer (a run starts the room before the prisoners)
event eSize: (n: int);

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    new Room();
    new Counter();
    while (i < n - 1) {
        new Prisoner();
        i = i + 1;
    }
}
machine Four { start state Init { entry { Run(4); } } }
machine Two { start state Init { entry { Run(2); } } }

// CountInvariant and TypeOK's bound on count after every step of the room; Safety: once count reaches 2 * (N - 1)
// everyone but the counter has raised A; Liveness: it does
spec Counts observes eSize, eInitA, eRaised, eLowered {
    var n: int;
    var up: bool;
    var total: int;
    var count: int;
    var raised: set[Prisoner];
    start cold state Init {
        on eSize do (m: (n: int)) {
            n = m.n;
        }
        on eInitA do (m: (up: bool)) {
            up = m.up;
            goto Counting;
        }
    }
    hot state Counting {
        on eRaised do (m: (p: Prisoner)) {
            Raise(m.p);
        }
        on eLowered do {
            Lower();
            if (count == 2 * (n - 1)) {
                assert sizeof(raised) == n - 1, "Safety: done before everyone raised A";
                goto Done;
            }
        }
    }
    cold state Done {
        on eRaised do (m: (p: Prisoner)) {
            Raise(m.p);
        }
        on eLowered do {
            Lower();
        }
    }
    fun Raise(p: Prisoner) {
        total = total + 1;
        raised += (p);
        up = true;
        Check();
    }
    fun Lower() {
        count = count + 1;
        up = false;
        Check();
    }
    fun Check() {
        var oneIfUp: int;
        if (up) {
            oneIfUp = 1;
        }
        assert count == total - oneIfUp || count == total - oneIfUp + 1, "CountInvariant";
        assert 0 <= count && count <= 2 * n - 1, "TypeOK: count out of range";
    }
}

test tcFour [main=Four]: assert Counts in { Four, Room, Counter, Prisoner };
test tcTwo [main=Two]: assert Counts in { Two, Room, Counter, Prisoner };
