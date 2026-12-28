// The cfgs' worlds: people and cars 2/2 (SafetySmall, LivenessMedium, LivenessLarge), 3/3 (SafetyMedium), 3/2
// (SafetyLarge); each with 2, 3 or 5 floors
// check: max-steps=1500 schedules=1000 ints=0..5
// not reached, not counted: Hall.Start on eHello, eCall defer (a run starts the hall first)
// not reached, not counted: Car.Asking on eDispatch defer (the hall's eDo comes first, in order)
// not reached, not counted: Person.Waiting on eArrive defer (the car's eBoarded comes first, in order)
init-condition nfloors() == 2 || nfloors() == 3 || nfloors() == 5;

event eWatch: (p: Person); // the person the liveness spec follows

fun Run(people: int, cars: int) {
    var i: int;
    var p: machine;
    new Hall();
    while (i < cars) {
        new Car();
        i = i + 1;
    }
    p = new Person();
    announce eWatch, (p = p as Person,);
    i = 1;
    while (i < people) {
        new Person();
        i = i + 1;
    }
}
machine Small { start state Init { entry { Run(2, 2); } } }
machine Medium { start state Init { entry { Run(3, 3); } } }
machine Large { start state Init { entry { Run(3, 2); } } }

// People get out where they asked to go
spec Arrivals observes eCall, eArrive {
    var going: map[Person, int];
    start state Watching {
        on eCall do (m: (p: Person, floor: int, dest: int)) {
            assert m.floor != m.dest, "a call to where one is";
            going[m.p] = m.dest;
        }
        on eArrive do (m: (floor: int)) {
            var p: Person;
            var ok: bool;
            foreach (p in keys(going)) {
                if (going[p] == m.floor) {
                    ok = true;
                }
            }
            assert ok, "someone got out where nobody was going";
        }
    }
}

// TemporalInvariant: a person who calls gets there
spec Liveness observes eWatch, eCall, eArrive {
    var who: Person;
    start cold state Init {
        on eWatch do (m: (p: Person)) {
            who = m.p;
            goto Idle;
        }
    }
    cold state Idle {
        on eCall do (m: (p: Person, floor: int, dest: int)) {
            if (m.p == who) {
                goto Waiting;
            }
        }
        ignore eArrive;
    }
    hot state Waiting {
        ignore eCall;
        on eArrive do {
            goto Idle; // an arrival of someone: the next call of who's is hot again
        }
    }
}

test tcSmall [main=Small]: assert Arrivals, Liveness in { Small, Hall, Car, Person };
test tcMedium [main=Medium]: assert Arrivals, Liveness in { Medium, Hall, Car, Person };
test tcLarge [main=Large]: assert Arrivals, Liveness in { Large, Hall, Car, Person };
