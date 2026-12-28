// Prisoners.tla as P: the switch room is a Room machine holding switches A and B, serving one visit at a time (the
// warden's pick, Next); the Counter is a Counter machine, every other prisoner a Prisoner machine, and each keeps
// asking to visit. A prisoner's visit raises A if it is down and the prisoner has raised it fewer than twice, or else
// flips B (NonCounterStep); the counter's lowers A and counts if it is up, or else flips B (CounterStep). A prisoner
// carries its own timesSwitched, the counter its count; the room tells each what its visit did. The room announces
// A at the start and each raise and lowering for PTst.

event eVisit: (p: Prisoner, mayRaise: bool);
event eVisited: (raised: bool);
event eCount;
event eCounted: (lowered: bool);
event eInitA: (up: bool);
event eRaised: (p: Prisoner);
event eLowered;

pure room(): Room;
pure counter(): Counter;
init-condition room() is Room && counter() is Counter;
init-condition forall (r: Room) :: r == room();
init-condition forall (c: Counter) :: c == counter();

machine Room {
    var switchAUp: bool;
    var switchBUp: bool;
    var initUp: bool; // A at the start, and how often it went up and down: for the proof
    var ups: int;
    var downs: int;
    start state Start {
        defer eVisit, eCount;
        entry { // Init: either way
            switchAUp = $;
            switchBUp = $;
            initUp = switchAUp;
            announce eInitA, (up = initUp,);
            ups = 0;
            downs = 0;
            goto Open;
        }
    }
    state Open {
        on eVisit do (m: (p: Prisoner, mayRaise: bool)) { // NonCounterStep
            if (!switchAUp && m.mayRaise) {
                switchAUp = true;
                ups = ups + 1;
                announce eRaised, (p = m.p,);
                send m.p, eVisited, (raised = true,);
            } else {
                switchBUp = !switchBUp;
                send m.p, eVisited, (raised = false,);
            }
        }
        on eCount do { // CounterStep
            if (switchAUp) {
                switchAUp = false;
                downs = downs + 1;
                announce eLowered;
                send counter(), eCounted, (lowered = true,);
            } else {
                switchBUp = !switchBUp;
                send counter(), eCounted, (lowered = false,);
            }
        }
    }
}

machine Prisoner {
    var timesSwitched: int;
    start state Start {
        entry {
            timesSwitched = 0;
            send room(), eVisit, (p = this, mayRaise = timesSwitched < 2);
            goto Visiting;
        }
    }
    state Visiting {
        on eVisited do (m: (raised: bool)) {
            if (m.raised) {
                timesSwitched = timesSwitched + 1;
            }
            send room(), eVisit, (p = this, mayRaise = timesSwitched < 2);
        }
    }
}

machine Counter {
    var count: int;
    start state Start {
        entry {
            count = 0;
            send room(), eCount;
            goto Counting;
        }
    }
    state Counting {
        on eCounted do (m: (lowered: bool)) {
            if (m.lowered) {
                count = count + 1;
            }
            send room(), eCount;
        }
    }
}

Lemma setup {
    invariant singletons: room() is Room && counter() is Counter;
    invariant one_room: forall (r: Room) :: r == room();
    invariant one_counter: forall (c: Counter) :: c == counter();
}
Lemma routing {
    invariant visit_to: forall (e: eVisit, m: machine) :: sent e && e targets m ==> m is Room && e.p is Prisoner;
    invariant visited_to: forall (e: eVisited, m: machine) :: sent e && e targets m ==> m is Prisoner;
    invariant count_to: forall (e: eCount, m: machine) :: sent e && e targets m ==> m is Room;
    invariant counted_to: forall (e: eCounted, m: machine) :: sent e && e targets m ==> m is Counter;
}
// One visit at a time each: a prisoner's request carries whether it may still raise A, and the answer follows
Lemma visits {
    invariant visit_may: forall (e: eVisit) :: inflight e ==> e.p is Visiting &&
        (e.mayRaise ==> e.p.timesSwitched < 2);
    invariant visited_may: forall (e: eVisited, p: Prisoner) :: inflight e && e targets p ==> p is Visiting &&
        (e.raised ==> p.timesSwitched < 2);
    invariant one_visit: forall (e: eVisit, f: eVisit) :: inflight e && inflight f && e.p == f.p ==> e == f;
    invariant one_visited: forall (e: eVisited, f: eVisited, p: Prisoner) :: inflight e && inflight f &&
        e targets p && f targets p ==> e == f;
    invariant visit_or_visited: forall (e: eVisit, f: eVisited) :: inflight e && inflight f ==> !(f targets e.p);
    invariant room_start: forall (r: Room, e: eCounted, f: eVisited) :: r is Start ==> !inflight e && !inflight f;
}
// CountInvariant, with the room's count of raises for the sum of timesSwitched: what the counter counted (the
// lowering on its way included) is what went down, and each down was an up, or A at the start
Theorem CountInvariant {
    invariant room_count: forall (r: Room) :: !(r is Start) ==> 0 <= r.ups && 0 <= r.downs &&
        (r.switchAUp == r.initUp ==> r.downs == r.ups) && (r.switchAUp && !r.initUp ==> r.downs + 1 == r.ups) &&
        (!r.switchAUp && r.initUp ==> r.downs == r.ups + 1);
    invariant counter_start: forall (e: eCount, f: eCounted) :: counter() is Start ==> !inflight e && !inflight f &&
        (!(room() is Start) ==> room().downs == 0);
    invariant count_sent: forall (e: eCount) :: inflight e ==> counter() is Counting &&
        (room() is Start ==> counter().count == 0) && (!(room() is Start) ==> counter().count == room().downs);
    invariant counted: forall (e: eCounted) :: inflight e ==> !(room() is Start) && counter() is Counting &&
        (e.lowered ==> counter().count + 1 == room().downs) && (!e.lowered ==> counter().count == room().downs);
    invariant one_count: forall (e: eCount, f: eCount) :: inflight e && inflight f ==> e == f;
    invariant one_counted: forall (e: eCounted, f: eCounted) :: inflight e && inflight f ==> e == f;
    invariant count_or_counted: forall (e: eCount, f: eCounted) :: !(inflight e && inflight f);
}
// TypeOK: timesSwitched in 0..2, count from 0; count's bound 2 * Cardinality(Prisoner) - 1 sums them
Theorem TypeOK {
    invariant times: forall (p: Prisoner) :: !(p is Start) ==> 0 <= p.timesSwitched && p.timesSwitched <= 2;
    invariant count: !(counter() is Start) ==> counter().count >= 0;
}

// Prisoners.cfg: INVARIANTS TypeOK CountInvariant, PROPERTIES Safety Liveness, for four prisoners; here any number.
// CountInvariant is proved with the room's raises for the sum of every timesSwitched; that sum, TypeOK's bound on
// count and Safety (count reaching 2 * (N - 1) means everyone raised A) aren't first-order. PTst's specs check them,
// with Liveness.
Proof Prisoners_cfg {
    prove setup, routing, visits, CountInvariant, TypeOK;
}
