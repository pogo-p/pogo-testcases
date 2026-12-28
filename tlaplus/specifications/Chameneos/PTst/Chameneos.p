// Chameneos.cfg's world, smaller: the mall and three or four creatures, any colours, N from 1 to 4
// check: max-steps=200 schedules=10000 ints=1..4
// not reached, not counted: Mall.Start on eEnter defer (a run starts the mall before the creatures)
// not reached, not counted: SumMet.Settled on eMeeting do (a meeting past N)

fun Run(n: int) {
    var i: int;
    new Mall();
    while (i < n) {
        new Chameneos();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Run(3); } } }
machine Four { start state Init { entry { Run(4); } } }

// SumMet: once N meetings were held and both creatures of each took it, their counts sum to 2N; a creature never meets
// itself, takes each meeting once and fades only after N
spec SumMet observes eMeeting, eCount {
    var meetings: int;
    var sum: int;
    var met: map[Chameneos, int];
    start cold state Meeting {
        on eMeeting do (m: (a: Chameneos, b: Chameneos, meetings: int)) {
            assert m.a != m.b, "a creature met itself";
            meetings = m.meetings;
            if (meetings == N()) {
                goto Settling;
            }
        }
        on eCount do (m: (c: Chameneos, met: int, faded: bool)) {
            Count(m.c, m.met, m.faded);
        }
    }
    hot state Settling {
        on eCount do (m: (c: Chameneos, met: int, faded: bool)) {
            Count(m.c, m.met, m.faded);
            if (sum == 2 * N()) {
                goto Settled;
            }
        }
    }
    cold state Settled {
        on eMeeting do {
            assert false, "a meeting past N";
        }
        on eCount do (m: (c: Chameneos, met: int, faded: bool)) {
            Count(m.c, m.met, m.faded);
        }
    }
    fun Count(c: Chameneos, n: int, faded: bool) {
        var was: int;
        if (c in met) {
            was = met[c];
        }
        if (faded) {
            assert n == was && meetings == N(), "faded before N meetings";
            return;
        }
        assert n == was + 1, "a meeting counted twice or skipped";
        met[c] = n;
        sum = sum + 1;
        assert sum <= 2 * meetings, "more counted than met";
    }
}

test tcThree [main=Three]: assert SumMet in { Three, Mall, Chameneos };
test tcFour [main=Four]: assert SumMet in { Four, Mall, Chameneos };
