// MC.cfg's world (a road of 8, the bridge 4..5) and a road of 4 with the bridge 2..3, where cars start queued; four
// cars, any of them either way
// check: max-steps=400 schedules=2000 ints=0..8
// not reached, not counted: Bridge.Start on eArrive, eMove defer (a run starts the bridge before the cars)
event eWatch: (c: Car); // the car the liveness specs follow

pure world(): int;
init-condition world() == 0 || world() == 1;
init-condition world() == 0 ==> startPos() == 1 && endPos() == 8 && startBridge() == 4 && endBridge() == 5;
init-condition world() == 1 ==> startPos() == 1 && endPos() == 4 && startBridge() == 2 && endBridge() == 3;

machine Main {
    start state Init {
        entry {
            var c: machine;
            new Bridge();
            c = new Car();
            announce eWatch, (c = c as Car,);
            new Car();
            new Car();
            new Car();
        }
    }
}

// Invariants as the cars go on and off: one car a cell, no more cars than cells, all one way
spec Safe observes eBridge {
    var at: map[Car, int];
    start state Watching {
        on eBridge do (m: (car: Car, pos: int, onBridge: bool)) {
            var c: Car;
            if (!m.onBridge) {
                at -= (m.car);
                return;
            }
            at[m.car] = m.pos;
            assert sizeof(at) <= endBridge() - startBridge() + 1, "more cars than cells";
            foreach (c in keys(at)) {
                assert c == m.car || at[c] != m.pos, "two cars on a cell";
                assert right(c) == right(m.car), "cars both ways on the bridge";
            }
        }
    }
}

// CarsEnterBridge: the car, off the bridge, gets on it
spec Enters observes eWatch, eBridge {
    var watched: Car;
    start cold state Start {
        on eWatch do (m: (c: Car)) {
            watched = m.c;
            goto Off;
        }
    }
    hot state Off {
        on eBridge do (m: (car: Car, pos: int, onBridge: bool)) {
            if (m.car == watched && m.onBridge) {
                goto On;
            }
        }
    }
    cold state On {
        on eBridge do (m: (car: Car, pos: int, onBridge: bool)) {
            if (m.car == watched && !m.onBridge) {
                goto Off;
            }
        }
    }
}

// CarsInBridgeExitBridge: the car, on the bridge, gets off it
spec Exits observes eWatch, eBridge {
    var watched: Car;
    start cold state Start {
        on eWatch do (m: (c: Car)) {
            watched = m.c;
            goto Off;
        }
    }
    cold state Off {
        on eBridge do (m: (car: Car, pos: int, onBridge: bool)) {
            if (m.car == watched && m.onBridge) {
                goto On;
            }
        }
    }
    hot state On {
        on eBridge do (m: (car: Car, pos: int, onBridge: bool)) {
            if (m.car == watched && !m.onBridge) {
                goto Off;
            }
        }
    }
}

test tcMC [main=Main]: assert Safe, Enters, Exits in { Main, Bridge, Car };
