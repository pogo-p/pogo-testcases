// DiningPhilosophersPCal.cfg's table, smaller: two, three and four philosophers, any seating
// check: exhaustive max-steps=60 ints=0..3
// not reached: Philosopher.Thinking on eFork do (its eThink is in its inbox before it hands a fork over)
// not reached, not counted: Eats.Fed on eEat ignore (clean forks are kept: one eats at a time, in turn round the table)
event eWatch: (p: Philosopher); // the philosopher the spec follows

// The table is fixed once the test's main machine has set it, so each size seats its philosophers itself
fun Seat(count: int) {
    var p: machine;
    var i: int;
    p = new Philosopher();
    announce eWatch, (p = p as Philosopher,);
    i = 1;
    while (i < count) {
        new Philosopher();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Seat(2); } } }
machine Three { start state Init { entry { Seat(3); } } }
machine Four { start state Init { entry { Seat(4); } } }

// NobodyStarves: a philosopher that is hungry eats again
spec Eats observes eWatch, eEat, eThink {
    var watched: machine;
    start cold state Start {
        on eWatch do (m: (p: Philosopher)) {
            watched = m.p;
            goto Starving;
        }
    }
    hot state Starving {
        on eEat do (m: (p: Philosopher)) {
            if (m.p == watched) {
                goto Fed;
            }
        }
        ignore eThink;
    }
    cold state Fed {
        on eThink do (m: (p: Philosopher)) {
            if (m.p == watched) {
                goto Starving;
            }
        }
        ignore eEat;
    }
}

test tcTwo [main=Two]: assert Eats in { Two, Philosopher };
test tcThree [main=Three]: assert Eats in { Three, Philosopher };
test tcFour [main=Four]: assert Eats in { Four, Philosopher };
