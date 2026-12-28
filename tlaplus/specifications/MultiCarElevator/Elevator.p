// Elevator.tla (a multi-car elevator system) as P: Car, Person and Hall machines. People pick a floor, call a car
// up or down, ride and get out; a car opens its doors for a call or a button, lets riders out and callers in, closes,
// moves a floor or stops at the end; the hall keeps the calls and who waits for them, and dispatches the closest
// car that is parked or coming that way. What a car does with shared state is a request to the hall, which checks
// TLA's guard on its side: open for a call, let callers in, close once none waits, move on past a call another car
// serves, stop. P differs: a call is a signed floor (up +f, down -f); the hall knows cars' floors and directions
// from their requests; a stopped car parks until dispatched, as nothing else it may do changes anything; callers
// get in and riders out one a step. TLA's PersonState is where each person is: calling, in a hall's waiting set,
// getting in, aboard a car, or at a floor.

event eHello: (c: Car, floor: int);
event eCall: (p: Person, floor: int, dest: int);
event eNext: (c: Car, k: int, button: bool, next: int); // a shut car's next move, from the call k it can serve
event eDo: (act: int);                                    // open (1), move (2) or stop (3)
event eDoors: (c: Car, k: int);                           // an open car: who gets in, else close
event eBoarding: (people: set[Person], dests: map[Person, int]); // who gets in, and where to; none: close
event eBoarded: (c: Car);
event eArrive: (floor: int);
event eDispatch: (floor: int, dir: int);
event eStep;

pure nfloors(): int; // floors are 1..nfloors()
pure hall(): Hall;
init-condition 1 <= nfloors() && nfloors() <= 100;
init-condition hall() is Hall && forall (h: Hall) :: h == hall();

fun Key(floor: int, dir: int): int { // a call: up from floor is floor, down is -floor
    if (dir == 1) {
        return floor;
    }
    return -floor;
}

machine Hall {
    var calls: set[int];                 // ActiveElevatorCalls
    var waiting: map[int, set[Person]];  // PeopleWaiting, by call
    var dest: map[Person, int];
    var opened: map[int, set[Car]];      // cars with doors open, by the call they serve
    var cars: set[Car];
    var pos: map[Car, int];              // each car's floor and direction (1 up, -1 down, 0 stationary)
    var dir: map[Car, int];

    start state Start {
        defer eHello, eCall;
        entry {
            calls = default(set[int]);
            waiting = default(map[int, set[Person]]);
            dest = default(map[Person, int]);
            opened = default(map[int, set[Car]]);
            cars = default(set[Car]);
            pos = default(map[Car, int]);
            dir = default(map[Car, int]);
            send this, eStep;
            goto Serving;
        }
    }
    state Serving {
        on eHello do (m: (c: Car, floor: int)) {
            cars += (m.c);
            pos[m.c] = m.floor;
            dir[m.c] = 0;
        }
        on eCall do (m: (p: Person, floor: int, dest: int)) { // CallElevator
            var k: int;
            if (m.dest > m.floor) {
                k = m.floor;
            } else {
                k = -m.floor;
            }
            if (!(k in waiting)) {
                waiting[k] = default(set[Person]);
            }
            waiting[k] += (m.p);
            dest[m.p] = m.dest;
            if (!(k in opened) || opened[k] == default(set[Car])) {
                calls += (k);
            }
        }
        on eNext do (m: (c: Car, k: int, button: bool, next: int)) {
            var d: Car;
            var served: bool; // another car is in place for the call too
            var inside: bool;
            inside = 1 <= m.next && m.next <= nfloors();
            if (m.k in calls) {
                foreach (d in cars) {
                    if (d != m.c && pos[d] == pos[m.c] && dir[d] == dir[m.c]) {
                        served = true;
                    }
                }
            }
            if ((m.k in calls || m.button) && (m.button || !inside || !served || $)) { // OpenElevatorDoors
                calls -= (m.k);
                if (!(m.k in opened)) {
                    opened[m.k] = default(set[Car]);
                }
                opened[m.k] += (m.c);
                send m.c, eDo, (act = 1,);
            } else if (inside) { // MoveElevator
                pos[m.c] = m.next;
                send m.c, eDo, (act = 2,);
            } else { // StopElevator
                dir[m.c] = 0;
                send m.c, eDo, (act = 3,);
            }
        }
        on eDoors do (m: (c: Car, k: int)) {
            if (m.k in waiting && waiting[m.k] != default(set[Person])) { // EnterElevator
                send m.c, eBoarding, (people = waiting[m.k], dests = dest);
                waiting[m.k] = default(set[Person]);
            } else { // CloseElevatorDoors
                opened[m.k] -= (m.c);
                send m.c, eBoarding, (people = default(set[Person]), dests = dest);
            }
        }
        on eStep do { // DispatchElevator
            var k: int;
            var f: int;
            var d: int;
            var c: Car;
            var best: Car;
            var found: bool;
            if (calls != default(set[int])) {
                k = choose(calls);
                if (k > 0) {
                    f = k;
                    d = 1;
                } else {
                    f = -k;
                    d = -1;
                }
                foreach (c in cars)
                    invariant found ==> best in cars && best in pos && best in dir && best is Car;
                {
                    if ((dir[c] == 0 || (dir[c] == d && (pos[c] == f || (d == 1 && f > pos[c]) ||
                            (d == -1 && f < pos[c])))) &&
                            (!found || Distance(pos[c], f) < Distance(pos[best], f))) {
                        best = c;
                        found = true;
                    }
                }
                if (found && dir[best] == 0) {
                    pos[best] = f;
                    dir[best] = d;
                    send best, eDispatch, (floor = f, dir = d);
                }
            }
            send this, eStep;
        }
    }
}

fun Distance(a: int, b: int): int {
    if (a > b) {
        return a - b;
    }
    return b - a;
}

machine Car {
    var floor: int;
    var dir: int;                        // 1 up, -1 down, 0 stationary
    var buttons: set[int];
    var riders: map[int, set[Person]];   // by where they go
    var aboard: map[Person, int];        // riders, and where each goes
    var load: set[Person];               // who is getting in, and where they go
    var dests: map[Person, int];

    start state Start {
        entry {
            floor = choose(nfloors()) + 1;
            dir = 0;
            buttons = default(set[int]);
            riders = default(map[int, set[Person]]);
            aboard = default(map[Person, int]);
            load = default(set[Person]);
            dests = default(map[Person, int]);
            send hall(), eHello, (c = this, floor = floor);
            goto Parked;
        }
    }
    state Parked { // stationary, doors shut
        on eDispatch do (m: (floor: int, dir: int)) {
            floor = m.floor;
            dir = m.dir;
            send this, eStep;
            goto Shut;
        }
    }
    state Shut {
        on eStep do {
            send hall(), eNext, (c = this, k = Key(floor, dir), button = floor in buttons, next = floor + dir);
            goto Asking;
        }
    }
    state Asking {
        defer eDispatch;
        on eDo do (m: (act: int)) {
            if (m.act == 1) {
                buttons -= (floor);
                send this, eStep;
                goto Open;
            } else if (m.act == 2) {
                floor = floor + dir;
                send this, eStep;
                goto Shut;
            }
            dir = 0;
            goto Parked;
        }
    }
    state Open { // people get in and out a person a step
        on eStep do {
            var q: Person;
            var d: int;
            if (load != default(set[Person])) { // EnterElevator
                q = choose(load);
                load -= (q);
                d = dests[q];
                if (!(d in riders)) {
                    riders[d] = default(set[Person]);
                }
                riders[d] += (q);
                aboard[q] = d;
                buttons += (d);
                send q, eBoarded, (c = this,);
                send this, eStep;
            } else if (floor in riders) { // ExitElevator
                q = choose(riders[floor]);
                riders[floor] -= (q);
                aboard -= (q);
                if (riders[floor] == default(set[Person])) {
                    riders -= (floor);
                }
                send q, eArrive, (floor = floor,);
                send this, eStep;
            } else {
                send hall(), eDoors, (c = this, k = Key(floor, dir));
                goto Doors;
            }
        }
    }
    state Doors {
        on eBoarding do (m: (people: set[Person], dests: map[Person, int])) {
            if (m.people == default(set[Person])) { // CloseElevatorDoors
                send this, eStep;
                goto Shut;
            }
            load = m.people;
            dests = m.dests;
            send this, eStep;
            goto Open;
        }
    }
}

machine Person {
    var at: int;
    var dest: int;

    start state Start {
        entry {
            at = choose(nfloors()) + 1;
            dest = choose(nfloors()) + 1;
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eStep do {
            var f: int;
            if ($) { // PickNewDestination
                f = choose(nfloors()) + 1;
                if (f != at) {
                    dest = f;
                }
                send this, eStep;
            } else if (at != dest) { // CallElevator
                send hall(), eCall, (p = this, floor = at, dest = dest);
                goto Waiting;
            } else {
                send this, eStep;
            }
        }
    }
    state Waiting {
        defer eArrive;
        on eBoarded do {
            goto Riding;
        }
    }
    state Riding {
        on eArrive do (m: (floor: int)) {
            at = m.floor;
            send this, eStep;
            goto Idle;
        }
    }
}

Lemma setup {
    invariant one_hall: hall() is Hall && forall (h: Hall) :: h == hall();
    invariant sizes: 1 <= nfloors() && nfloors() <= 100;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Hall || m is Car || m is Person;
    invariant hello_to: forall (e: eHello, m: machine) :: sent e && e targets m ==> m is Hall;
    invariant call_to: forall (e: eCall, m: machine) :: sent e && e targets m ==> m is Hall;
    invariant next_to: forall (e: eNext, m: machine) :: sent e && e targets m ==> m is Hall;
    invariant doors_to: forall (e: eDoors, m: machine) :: sent e && e targets m ==> m is Hall;
    invariant do_to: forall (e: eDo, m: machine) :: sent e && e targets m ==> m is Car;
    invariant boarding_to: forall (e: eBoarding, m: machine) :: sent e && e targets m ==> m is Car;
    invariant dispatch_to: forall (e: eDispatch, m: machine) :: sent e && e targets m ==> m is Car;
    invariant boarded_to: forall (e: eBoarded, m: machine) :: sent e && e targets m ==> m is Person;
    invariant arrive_to: forall (e: eArrive, m: machine) :: sent e && e targets m ==> m is Person;
}
// Before the hall starts, cars have said hello and people may have called
Lemma boot {
    invariant cars: forall (c: Car) :: hall() is Start ==> c is Start || c is Parked;
    invariant people: forall (p: Person) :: hall() is Start ==> p is Start || p is Idle || p is Waiting;
    invariant no_next: forall (e: eNext) :: hall() is Start ==> !inflight e;
    invariant no_doors: forall (e: eDoors) :: hall() is Start ==> !inflight e;
    invariant no_do: forall (e: eDo) :: hall() is Start ==> !inflight e;
    invariant no_boarding: forall (e: eBoarding) :: hall() is Start ==> !inflight e;
    invariant no_dispatch: forall (e: eDispatch) :: hall() is Start ==> !inflight e;
    invariant no_boarded: forall (e: eBoarded) :: hall() is Start ==> !inflight e;
    invariant no_arrive: forall (e: eArrive) :: hall() is Start ==> !inflight e;
}
Lemma steps {
    invariant step_hall: forall (e: eStep, h: Hall) :: inflight e && e targets h ==> h is Serving;
    invariant step_car: forall (e: eStep, c: Car) :: inflight e && e targets c ==> c is Shut || c is Open;
    invariant step_person: forall (e: eStep, p: Person) :: inflight e && e targets p ==> p is Idle;
    invariant step_one: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
}
// A car: within the floors, going up or down unless parked, and parked empty; its doors open where it stopped
Lemma cars {
    invariant active: forall (c: Car) :: (c is Shut || c is Asking || c is Open || c is Doors) ==>
        (c.dir == 1 || c.dir == -1) && 1 <= c.floor && c.floor <= nfloors();
    invariant parked: forall (c: Car) :: c is Parked ==> c.dir == 0 && 1 <= c.floor && c.floor <= nfloors();
    invariant parked_empty: forall (c: Car, f: int) :: c is Parked ==> !(f in c.riders) && !(f in c.buttons);
    invariant shut_load: forall (c: Car, q: Person) :: !(c is Start) && !(c is Open) ==> !(q in c.load);
    invariant opened: forall (c: Car) :: (c is Open || c is Doors) ==> !(c.floor in c.buttons);
    invariant doors: forall (c: Car) :: c is Doors ==> !(c.floor in c.riders);
    invariant pressed: forall (c: Car, f: int) :: !(c is Start) && f in c.buttons ==> 1 <= f && f <= nfloors() &&
        (f > c.floor ==> c.dir == 1) && (f < c.floor ==> c.dir == -1);
    invariant ridden: forall (c: Car, f: int) :: !(c is Start) && f in c.riders ==>
        (f in c.buttons || (f == c.floor && c is Open)) && c.riders[f] != default(set[Person]);
    invariant riders_real: forall (c: Car, f: int) :: !(c is Start) && f in c.riders ==>
        !(default(Person) in c.riders[f]);
    invariant aboard: forall (c: Car, f: int, q: Person) :: !(c is Start) && f in c.riders && q in c.riders[f] ==>
        q in c.aboard && c.aboard[q] == f;
    invariant aboard_back: forall (c: Car, q: Person) :: !(c is Start) && q in c.aboard ==>
        c.aboard[q] in c.riders && q in c.riders[c.aboard[q]];
    invariant load_real: forall (c: Car) :: !(c is Start) ==> !(default(Person) in c.load);
    invariant loading: forall (c: Car, q: Person) :: !(c is Start) && q in c.load ==> c is Open &&
        q in c.dests && 1 <= c.dests[q] && c.dests[q] <= nfloors() &&
        c.dests[q] != c.floor && (c.dests[q] > c.floor ==> c.dir == 1) && (c.dests[q] < c.floor ==> c.dir == -1);
}
// Requests between cars and the hall: one at a time, and what the hall answers holds of the car still
Lemma talk {
    invariant cars_known: forall (h: Hall, c: Car) :: !(h is Start) ==> (c in h.cars) == (c in h.dir) &&
        (c in h.cars) == (c in h.pos);
    invariant hello: forall (e: eHello) :: inflight e ==> e.c is Parked && (hall() is Start || !(e.c in hall().cars));
    invariant hello_one: forall (e: eHello, f: eHello) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant known: forall (c: Car) :: (c is Shut || c is Open || c is Doors) ==> c in hall().cars &&
        hall().dir[c] != 0;
    invariant asking: forall (c: Car) :: c is Asking ==> c in hall().cars;
    invariant start_car: forall (c: Car, e: eHello) :: c is Start ==> (hall() is Start || !(c in hall().cars)) &&
        !(inflight e && e.c == c);
    invariant next: forall (e: eNext) :: inflight e ==> e.c is Asking && e.button == (e.c.floor in e.c.buttons) &&
        e.next == e.c.floor + e.c.dir && (e.c.dir == 1 ==> e.k == e.c.floor) &&
        (e.c.dir == -1 ==> e.k == -e.c.floor) && hall().dir[e.c] != 0;
    invariant next_one: forall (e: eNext, f: eNext) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant next_do: forall (e: eNext, d: eDo) :: inflight e && inflight d ==> !(d targets e.c);
    invariant did: forall (d: eDo, c: Car) :: inflight d && d targets c ==> c is Asking &&
        (d.act == 1 || d.act == 2 || d.act == 3) &&
        (d.act == 1 ==> (c.dir == 1 ==> c.floor in hall().opened && c in hall().opened[c.floor]) &&
            (c.dir == -1 ==> -c.floor in hall().opened && c in hall().opened[-c.floor])) &&
        (d.act != 1 ==> !(c.floor in c.buttons)) &&
        (d.act == 2 ==> 1 <= c.floor + c.dir && c.floor + c.dir <= nfloors()) &&
        (d.act == 3 ==> !(1 <= c.floor + c.dir && c.floor + c.dir <= nfloors())) &&
        (d.act != 3 ==> hall().dir[c] != 0);
    invariant do_one: forall (d: eDo, e: eDo, c: Car) :: inflight d && inflight e && d targets c && e targets c ==>
        d == e;
    invariant open: forall (c: Car) :: c is Open ==>
        (c.dir == 1 ==> c.floor in hall().opened && c in hall().opened[c.floor]) &&
        (c.dir == -1 ==> -c.floor in hall().opened && c in hall().opened[-c.floor]);
    invariant doors_msg: forall (e: eDoors) :: inflight e ==> e.c is Doors && (e.c.dir == 1 ==> e.k == e.c.floor) &&
        (e.c.dir == -1 ==> e.k == -e.c.floor) && e.k in hall().opened && e.c in hall().opened[e.k];
    invariant boarding_open: forall (b: eBoarding, c: Car) :: inflight b && b targets c &&
        b.people != default(set[Person]) ==>
        (c.dir == 1 ==> c.floor in hall().opened && c in hall().opened[c.floor]) &&
        (c.dir == -1 ==> -c.floor in hall().opened && c in hall().opened[-c.floor]);
    invariant doors_one: forall (e: eDoors, f: eDoors) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant doors_boarding: forall (e: eDoors, b: eBoarding) :: inflight e && inflight b ==> !(b targets e.c);
    invariant boarding: forall (b: eBoarding, c: Car) :: inflight b && b targets c ==> c is Doors;
    invariant boarding_real: forall (b: eBoarding) :: inflight b ==> !(default(Person) in b.people);
    invariant boarding_one: forall (b: eBoarding, d: eBoarding, c: Car) :: inflight b && inflight d && b targets c &&
        d targets c ==> b == d;
    invariant boarding_dests: forall (b: eBoarding, c: Car, q: Person) :: inflight b && b targets c &&
        q in b.people ==> q in b.dests && 1 <= b.dests[q] && b.dests[q] <= nfloors() &&
        b.dests[q] != c.floor && (b.dests[q] > c.floor ==> c.dir == 1) && (b.dests[q] < c.floor ==> c.dir == -1);
    invariant dispatch: forall (e: eDispatch, c: Car) :: inflight e && e targets c ==> (c is Parked || c is Asking) &&
        c in hall().cars && hall().dir[c] != 0 && 1 <= e.floor && e.floor <= nfloors() &&
        (e.dir == 1 || e.dir == -1);
    invariant dispatch_one: forall (e: eDispatch, f: eDispatch, c: Car) :: inflight e && inflight f &&
        e targets c && f targets c ==> e == f;
    invariant dispatch_next: forall (e: eDispatch, f: eNext) :: inflight e && inflight f ==> !(e targets f.c);
    invariant dispatch_do: forall (e: eDispatch, d: eDo, c: Car) :: inflight e && inflight d && e targets c &&
        d targets c ==> d.act == 3;
    invariant stopped: forall (h: Hall, c: Car) :: !(h is Start) && c in h.cars && h.dir[c] == 0 ==>
        c is Parked || c is Asking;
    invariant stopped_next: forall (h: Hall, c: Car, e: eNext) :: !(h is Start) && c in h.cars && h.dir[c] == 0 &&
        inflight e ==> e.c != c;
    invariant stopped_do: forall (h: Hall, c: Car, d: eDo) :: !(h is Start) && c in h.cars && h.dir[c] == 0 &&
        inflight d && d targets c ==> d.act == 3;
    invariant cars_only: forall (h: Hall) :: !(h is Start) ==> !(default(Car) in h.cars);
}
// The hall: a call has someone waiting for it, and none while a car's doors are open for it; who waits for a call
// goes that way
Lemma waits {
    invariant ghosts: forall (h: Hall, k: int) :: !(h is Start) && k in h.calls ==> k in h.waiting &&
        h.waiting[k] != default(set[Person]);
    invariant served: forall (h: Hall, k: int, c: Car) :: !(h is Start) && k in h.opened && c in h.opened[k] ==>
        !(k in h.calls);
    invariant waiters: forall (h: Hall, k: int, p: Person) :: !(h is Start) && k in h.waiting &&
        p in h.waiting[k] ==> p in h.dest && 1 <= h.dest[p] && h.dest[p] <= nfloors() &&
        (k > 0 ==> h.dest[p] > k) && (k < 0 ==> h.dest[p] < -k);
    invariant calls_real: forall (h: Hall, k: int) :: !(h is Start) && k in h.waiting ==>
        !(default(Person) in h.waiting[k]) && (k > 0 ==> k < nfloors()) && (k <= 0 ==> 1 < -k && -k <= nfloors());
    invariant call_msg: forall (e: eCall) :: inflight e ==> 1 <= e.floor && e.floor <= nfloors() && 1 <= e.dest &&
        e.dest <= nfloors() && e.floor != e.dest && e.p != default(Person);
    invariant arrive_msg: forall (a: eArrive) :: inflight a ==> 1 <= a.floor && a.floor <= nfloors();
}
// Where each person is: calling, waiting for a call, getting in, aboard, or getting out; in one place at a time
Lemma people {
    invariant person: forall (p: Person) :: !(p is Start) ==> 1 <= p.at && p.at <= nfloors() && 1 <= p.dest &&
        p.dest <= nfloors();
    invariant calling: forall (e: eCall) :: inflight e ==> e.p is Waiting;
    invariant call_one: forall (e: eCall, f: eCall) :: inflight e && inflight f && e.p == f.p ==> e == f;
    invariant call_waiting: forall (e: eCall, k: int) :: inflight e && !(hall() is Start) && k in hall().waiting ==>
        !(e.p in hall().waiting[k]);
    invariant call_riding: forall (e: eCall, c: Car) :: inflight e && !(c is Start) ==>
        !(e.p in c.aboard) && !(e.p in c.load);
    invariant call_boarding: forall (e: eCall, b: eBoarding) :: inflight e && inflight b ==> !(e.p in b.people);
    invariant call_boarded: forall (e: eCall, b: eBoarded) :: inflight e && inflight b ==> !(b targets e.p);
    invariant call_arrive: forall (e: eCall, a: eArrive) :: inflight e && inflight a ==> !(a targets e.p);
    invariant waiter: forall (k: int, p: Person) :: !(hall() is Start) && k in hall().waiting &&
        p in hall().waiting[k] ==> p is Waiting;
    invariant waiter_one: forall (k: int, j: int, p: Person) :: !(hall() is Start) && k in hall().waiting &&
        j in hall().waiting && p in hall().waiting[k] && p in hall().waiting[j] ==> k == j;
    invariant waiter_riding: forall (k: int, p: Person, c: Car) :: !(hall() is Start) && !(c is Start) &&
        k in hall().waiting && p in hall().waiting[k] ==> !(p in c.aboard) && !(p in c.load);
    invariant waiter_boarding: forall (k: int, p: Person, b: eBoarding) :: !(hall() is Start) &&
        k in hall().waiting && p in hall().waiting[k] && inflight b ==> !(p in b.people);
    invariant waiter_boarded: forall (k: int, p: Person, b: eBoarded) :: !(hall() is Start) &&
        k in hall().waiting && p in hall().waiting[k] && inflight b ==> !(b targets p);
    invariant waiter_arrive: forall (k: int, p: Person, a: eArrive) :: !(hall() is Start) &&
        k in hall().waiting && p in hall().waiting[k] && inflight a ==> !(a targets p);
    invariant boarder: forall (b: eBoarding, q: Person) :: inflight b && q in b.people ==> q is Waiting;
    invariant boarder_one: forall (b: eBoarding, d: eBoarding, q: Person) :: inflight b && inflight d &&
        q in b.people && q in d.people ==> b == d;
    invariant boarder_riding: forall (b: eBoarding, q: Person, c: Car) :: inflight b && q in b.people &&
        !(c is Start) ==> !(q in c.aboard) && !(q in c.load);
    invariant boarder_arrive: forall (b: eBoarding, q: Person, a: eArrive) :: inflight b && q in b.people &&
        inflight a ==> !(a targets q);
    invariant boarder_boarded: forall (b: eBoarding, q: Person, d: eBoarded) :: inflight b && q in b.people &&
        inflight d ==> !(d targets q);
    invariant loader: forall (c: Car, q: Person) :: !(c is Start) && q in c.load ==> q is Waiting;
    invariant loader_one: forall (c: Car, d: Car, q: Person) :: !(c is Start) && !(d is Start) && q in c.load &&
        q in d.load ==> c == d;
    invariant loader_riding: forall (c: Car, d: Car, q: Person) :: !(c is Start) && !(d is Start) &&
        q in c.load ==> !(q in d.aboard);
    invariant loader_arrive: forall (c: Car, q: Person, a: eArrive) :: !(c is Start) && q in c.load && inflight a ==>
        !(a targets q);
    invariant loader_boarded: forall (c: Car, q: Person, d: eBoarded) :: !(c is Start) && q in c.load &&
        inflight d ==> !(d targets q);
    invariant rider: forall (c: Car, q: Person) :: !(c is Start) && q in c.aboard ==> q is Waiting || q is Riding;
    invariant rider_one: forall (c: Car, d: Car, q: Person) :: !(c is Start) && !(d is Start) && q in c.aboard &&
        q in d.aboard ==> c == d;
    invariant rider_arrive: forall (c: Car, q: Person, a: eArrive) :: !(c is Start) && q in c.aboard &&
        inflight a ==> !(a targets q);
    invariant boarded: forall (b: eBoarded, q: Person) :: inflight b && b targets q ==> q is Waiting;
    invariant boarded_one: forall (b: eBoarded, d: eBoarded, q: Person) :: inflight b && inflight d &&
        b targets q && d targets q ==> b == d;
    invariant arrive: forall (a: eArrive, q: Person) :: inflight a && a targets q ==> q is Waiting || q is Riding;
    invariant arrive_one: forall (a: eArrive, d: eArrive, q: Person) :: inflight a && inflight d && a targets q &&
        d targets q ==> a == d;
    invariant idle: forall (q: Person, k: int) :: (q is Idle || q is Start) && !(hall() is Start) &&
        k in hall().waiting ==> !(q in hall().waiting[k]);
    invariant idle_riding: forall (q: Person, c: Car) :: (q is Idle || q is Start) && !(c is Start) ==>
        !(q in c.aboard) && !(q in c.load);
    invariant idle_boarding: forall (q: Person, b: eBoarding) :: (q is Idle || q is Start) && inflight b ==>
        !(q in b.people);
    invariant idle_boarded: forall (q: Person, b: eBoarded) :: (q is Idle || q is Start) && inflight b ==>
        !(b targets q);
    invariant idle_arrive: forall (q: Person, a: eArrive) :: (q is Idle || q is Start) && inflight a ==>
        !(a targets q);
    invariant idle_call: forall (q: Person, e: eCall) :: (q is Idle || q is Start) && inflight e ==> e.p != q;
}
// SafetyInvariant: a car's button is pressed only for where a rider goes; a rider not there yet goes the car's way;
// a call has someone waiting for it. TypeInvariant is P's typing, and the floors' bounds above.
Theorem SafetyInvariant {
    invariant buttons: forall (c: Car, f: int) :: !(c is Start) && f in c.buttons ==> f in c.riders &&
        c.riders[f] != default(set[Person]);
    invariant heading: forall (c: Car, f: int, q: Person) :: !(c is Start) && f in c.riders && q in c.riders[f] ==>
        (f > c.floor ==> c.dir == 1) && (f < c.floor ==> c.dir == -1);
    invariant calls: forall (h: Hall, k: int) :: !(h is Start) && k in h.calls ==> k in h.waiting &&
        h.waiting[k] != default(set[Person]);
}

// ElevatorSafety{Small,Medium,Large}.cfg: INVARIANTS TypeInvariant and SafetyInvariant, for 2 or 3 people and cars,
// 2 to 5 floors; the proof is for any number
Proof ElevatorSafetySmall_cfg {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
Proof ElevatorSafetyMedium_cfg {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
Proof ElevatorSafetyLarge_cfg {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
// ElevatorLiveness{Medium,Large}.cfg: the same, and PROPERTY TemporalInvariant: a call is served, a person who waits
// gets there. Not proved: TemporalInvariant, which needs TLA's fairness; PTst checks that a person gets there.
Proof ElevatorLivenessMedium_cfg {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
Proof ElevatorLivenessLarge_cfg {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
// Elevator_proof.tla: THEOREMS TypeCorrect and SafetyCorrect, Spec => [](TypeInvariant /\ SafetyInvariant)
Proof Elevator_proof {
    prove setup, boot, steps, cars, talk, waits, people, SafetyInvariant;
}
