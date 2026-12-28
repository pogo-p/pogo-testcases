// DiningPhilosophers.cfg's table, smaller: three philosophers (two odd ones side by side where the count wraps) and
// four, with any seating and numbering that fits
// check: max-steps=300 worlds=40
event eWatch: (p: Philosopher); // the philosopher the spec follows; they are alike but for parity

machine Three {
    start state Init {
        entry {
            var p: machine;
            new Fork(); new Fork(); new Fork();
            p = new Philosopher();
            announce eWatch, (p = p as Philosopher,);
            new Philosopher(); new Philosopher();
        }
    }
}
machine Four {
    start state Init {
        entry {
            var p: machine;
            new Fork(); new Fork(); new Fork(); new Fork();
            p = new Philosopher();
            announce eWatch, (p = p as Philosopher,);
            new Philosopher(); new Philosopher(); new Philosopher();
        }
    }
}

// NoStarvation, and so NoLivelock: a philosopher that takes a fork eats
spec Eats observes eWatch, eTake, eDone {
    var watched: machine;
    start cold state Start {
        on eWatch do (m: (p: Philosopher)) {
            watched = m.p;
            goto Full;
        }
    }
    cold state Full {
        on eTake do (m: (p: Philosopher)) {
            if (m.p == watched) {
                goto Hungry;
            }
        }
        ignore eDone;
    }
    hot state Hungry {
        ignore eTake;
        on eDone do (m: (p: Philosopher)) {
            if (m.p == watched) {
                goto Full;
            }
        }
    }
}

test tcThree [main=Three]: assert Eats in { Three, Philosopher, Fork };
test tcFour [main=Four]: assert Eats in { Four, Philosopher, Fork };
