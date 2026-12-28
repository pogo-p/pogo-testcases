// Prisoner.tla as P: the special cell is a Cell machine holding the light, serving one visit at a time (the warden's
// pick, WardenAction); the designated counter is a Counter machine, every other prisoner a Prisoner machine. Each
// keeps asking to visit. A prisoner's visit turns the light on if it is off and the prisoner has signalled fewer
// than SignalLimit times (StandardAction), the counter's turns it off and counts (CounterAction), and the counter
// announces once its count reaches VictoryThreshold. A prisoner carries its own signalled, the counter its count;
// the cell tells each what its visit did. The cell announces visits (has_visited) and the counter victory for PTst.

event eVisit: (p: Prisoner, mayTurnOn: bool);
event eVisited: (turnedOn: bool);
event eCount;
event eCounted: (turnedOff: bool);
event eInCell: (p: machine);
event eAnnounce;

// Prisoner is the Prisoner machines and the counter, size() of them; lightUnknown() is Light_Unknown
pure size(): int;
pure lightUnknown(): bool;
pure cell(): Cell;
pure counter(): Counter;
init-condition size() >= 1 && cell() is Cell && counter() is Counter;
init-condition forall (c: Cell) :: c == cell();
init-condition forall (c: Counter) :: c == counter();

fun SignalLimit(): int {
    if (lightUnknown()) {
        return 2;
    }
    return 1;
}
fun VictoryThreshold(): int {
    if (lightUnknown()) {
        return size() * 2 - 1;
    }
    return size();
}

machine Cell {
    var lit: bool;    // light = "on"
    var initOn: bool; // the light at the start, and how often it went on and off: for the proof
    var ons: int;
    var offs: int;
    start state Start {
        defer eVisit, eCount;
        entry { // Init: off, or either if Light_Unknown
            lit = lightUnknown() && $;
            initOn = lit;
            ons = 0;
            offs = 0;
            goto Open;
        }
    }
    state Open {
        on eVisit do (m: (p: Prisoner, mayTurnOn: bool)) { // StandardAction
            announce eInCell, (p = m.p,);
            if (!lit && m.mayTurnOn) {
                lit = true;
                ons = ons + 1;
                send m.p, eVisited, (turnedOn = true,);
            } else {
                send m.p, eVisited, (turnedOn = false,);
            }
        }
        on eCount do { // CounterAction
            announce eInCell, (p = counter(),);
            if (lit) {
                lit = false;
                offs = offs + 1;
                send counter(), eCounted, (turnedOff = true,);
            } else {
                send counter(), eCounted, (turnedOff = false,);
            }
        }
    }
}

machine Prisoner {
    var signalled: int;
    start state Start {
        entry {
            signalled = 0;
            send cell(), eVisit, (p = this, mayTurnOn = signalled < SignalLimit());
            goto Visiting;
        }
    }
    state Visiting {
        on eVisited do (m: (turnedOn: bool)) {
            if (m.turnedOn) {
                signalled = signalled + 1;
            }
            send cell(), eVisit, (p = this, mayTurnOn = signalled < SignalLimit());
        }
    }
}

machine Counter {
    var count: int;
    start state Start {
        entry {
            count = 1;
            send cell(), eCount;
            goto Counting;
        }
    }
    state Counting {
        on eCounted do (m: (turnedOff: bool)) {
            if (m.turnedOff) {
                count = count + 1;
            }
            if (count >= VictoryThreshold()) { // announced
                announce eAnnounce;
                goto Announced;
            }
            send cell(), eCount;
        }
    }
    state Announced {}
}

Lemma setup {
    invariant singletons: size() >= 1 && cell() is Cell && counter() is Counter;
    invariant one_cell: forall (c: Cell) :: c == cell();
    invariant one_counter: forall (c: Counter) :: c == counter();
}
Lemma routing {
    invariant visit_to: forall (e: eVisit, m: machine) :: sent e && e targets m ==> m is Cell && e.p is Prisoner;
    invariant visited_to: forall (e: eVisited, m: machine) :: sent e && e targets m ==> m is Prisoner;
    invariant count_to: forall (e: eCount, m: machine) :: sent e && e targets m ==> m is Cell;
    invariant counted_to: forall (e: eCounted, m: machine) :: sent e && e targets m ==> m is Counter;
}
// One visit at a time each: a prisoner's request carries whether it may still signal, and the answer follows
Lemma visits {
    invariant visit_may: forall (e: eVisit) :: inflight e ==> !(e.p is Start) && e.p is Visiting &&
        (e.mayTurnOn ==> e.p.signalled < SignalLimit());
    invariant visited_may: forall (e: eVisited, p: Prisoner) :: inflight e && e targets p ==> p is Visiting &&
        (e.turnedOn ==> p.signalled < SignalLimit());
    invariant one_visit: forall (e: eVisit, f: eVisit) :: inflight e && inflight f && e.p == f.p ==> e == f;
    invariant one_visited: forall (e: eVisited, f: eVisited, p: Prisoner) :: inflight e && inflight f &&
        e targets p && f targets p ==> e == f;
    invariant visit_or_visited: forall (e: eVisit, f: eVisited) :: inflight e && inflight f ==> !(f targets e.p);
}
// What the counter counted is what the cell turned off; each off was an on, or the light at the start
Lemma counting {
    invariant cell_count: forall (c: Cell) :: !(c is Start) ==> 0 <= c.ons && 0 <= c.offs &&
        (c.lit == c.initOn ==> c.offs == c.ons) && (c.lit && !c.initOn ==> c.offs + 1 == c.ons) &&
        (!c.lit && c.initOn ==> c.offs == c.ons + 1);
    invariant count_sent: forall (e: eCount) :: inflight e && !(cell() is Start) ==>
        counter() is Counting && counter().count == cell().offs + 1;
    invariant count_start: forall (e: eCount) :: inflight e && cell() is Start ==> counter() is Counting &&
        counter().count == 1;
    invariant counted: forall (e: eCounted) :: inflight e ==> !(cell() is Start) && counter() is Counting &&
        (e.turnedOff ==> counter().count == cell().offs) && (!e.turnedOff ==> counter().count == cell().offs + 1);
    invariant one_count: forall (e: eCount, f: eCount) :: inflight e && inflight f ==> e == f;
    invariant one_counted: forall (e: eCounted, f: eCounted) :: inflight e && inflight f ==> e == f;
    invariant count_or_counted: forall (e: eCount, f: eCounted) :: !(inflight e && inflight f);
    invariant cell_start: forall (c: Cell, e: eCounted, f: eVisited) :: c is Start ==> !inflight e && !inflight f;
    invariant counter_start: forall (e: eCount, f: eCounted) :: counter() is Start ==> !inflight e && !inflight f &&
        (!(cell() is Start) ==> cell().offs == 0);
}
// TypeOK: signalled in 0..SignalLimit, count from 1; the bound VictoryThreshold + 1 sums every prisoner's signals
Theorem TypeOK {
    invariant signalled: forall (p: Prisoner) :: !(p is Start) ==> 0 <= p.signalled &&
        p.signalled <= SignalLimit();
    invariant count: !(counter() is Start) ==> counter().count >= 1;
}

// Each model: INVARIANTS TypeOK VictoryOK, PROPERTY Terminating, for Alice, Bob and Eve or Alice alone, the light off
// or unknown; here any number. Not proved: VictoryOK (and TypeOK's count bound) count the signals of every prisoner,
// a sum against Cardinality(Prisoner), not first-order; PTst's specs check them and Terminating.
Proof Prisoner_cfg {
    prove setup, routing, visits, counting, TypeOK;
}
Proof PrisonerLightUnknown_cfg {
    prove setup, routing, visits, counting, TypeOK;
}
Proof PrisonerSolo_cfg {
    prove setup, routing, visits, counting, TypeOK;
}
Proof PrisonerSoloLightUnknown_cfg {
    prove setup, routing, visits, counting, TypeOK;
}
