// SingleLaneBridge.tla as P: a Car machine per car and the bridge a Bridge machine holding what TLA's guards read in
// one step: which car is on each bridge cell (Location inside Bridge), the cars' direction there, and the queue
// (WaitingBeforeBridge). A car drives outside the bridge by itself (MoveOutsideBridge, an eStep it sends itself) and
// queues on reaching the cell before it (ChangeLocation's Append); the bridge lets the queue's head on when the bridge
// is empty, or one way and its first cell free (EnterBridge, an eTryEnter it sends itself); a car on the bridge asks
// it to move (MoveInsideBridge, or MoveOutsideBridge off the last cell). The bridge announces cars on and off for PTst.

event eStep;
event eArrive: (car: Car);
event eTryEnter;
event eEntered: (pos: int);
event eMove: (car: Car, pos: int);
event eMoved: (pos: int, onBridge: bool);
event eBridge: (car: Car, pos: int, onBridge: bool);

// Positions are startPos()..endPos() and the bridge startBridge()..endBridge() inside them; right(c) is CarsRight
pure startPos(): int;
pure endPos(): int;
pure startBridge(): int;
pure endBridge(): int;
pure right(c: Car): bool;
pure bridge(): Bridge;
init-condition startPos() < startBridge() && startBridge() <= endBridge() && endBridge() < endPos();
init-condition bridge() is Bridge && forall (b: Bridge) :: b == bridge();

// RMove and LMove: right cars count down, left ones up, round the road
fun NextPos(r: bool, pos: int): int {
    if (r) {
        if (pos > startPos()) {
            return pos - 1;
        }
        return endPos();
    }
    if (pos < endPos()) {
        return pos + 1;
    }
    return startPos();
}
fun InBridge(pos: int): bool {
    return startBridge() <= pos && pos <= endBridge();
}
// the cell a car queues on, before the bridge in its direction
fun Before(r: bool): int {
    if (r) {
        return endBridge() + 1;
    }
    return startBridge() - 1;
}

machine Car {
    var pos: int; // Location, as of the bridge's last answer while on it
    start state Start {
        entry { // Init: right cars at EndPos, left ones at StartPos; those before the bridge queue
            pos = startPos();
            if (right(this)) {
                pos = endPos();
            }
            Drive();
        }
    }
    state Driving {
        on eStep do { // MoveOutsideBridge
            pos = NextPos(right(this), pos);
            Drive();
        }
    }
    state Waiting {
        on eEntered do (m: (pos: int)) {
            pos = m.pos;
            send bridge(), eMove, (car = this, pos = pos);
            goto Crossing;
        }
    }
    state Crossing {
        on eMoved do (m: (pos: int, onBridge: bool)) {
            pos = m.pos;
            if (m.onBridge) {
                send bridge(), eMove, (car = this, pos = pos);
            } else {
                Drive();
            }
        }
    }
    fun Drive() {
        if (pos == Before(right(this))) {
            send bridge(), eArrive, (car = this,);
            goto Waiting;
        }
        send this, eStep;
        goto Driving;
    }
}

machine Bridge {
    var cell: map[int, Car]; // the car on each bridge cell
    var dir: bool;           // right(c) of every car on it
    var queue: seq[Car];
    var trying: bool;        // an eTryEnter is on its way
    start state Start {
        defer eArrive, eMove;
        entry {
            cell = default(map[int, Car]);
            dir = false;
            queue = default(seq[Car]);
            trying = false;
            goto Open;
        }
    }
    state Open {
        on eArrive do (m: (car: Car)) {
            queue += (sizeof(queue), m.car);
            Wake();
        }
        on eTryEnter do { // EnterBridge: the head goes on if the bridge is empty, or one way with its first cell free
            var head: Car;
            var first: int;
            trying = false;
            head = queue[0];
            first = NextPos(right(head), Before(right(head)));
            if (sizeof(cell) == 0 || (right(head) == dir && !(first in cell))) {
                cell[first] = head;
                dir = right(head);
                queue -= (0);
                announce eBridge, (car = head, pos = first, onBridge = true);
                send head, eEntered, (pos = first);
            }
            Wake();
        }
        on eMove do (m: (car: Car, pos: int)) { // MoveInsideBridge, or off the bridge, when the next cell is free
            var next: int;
            next = NextPos(right(m.car), m.pos);
            if (!InBridge(next)) {
                cell -= (m.pos);
                announce eBridge, (car = m.car, pos = m.pos, onBridge = false);
                send m.car, eMoved, (pos = next, onBridge = false);
                Wake();
            } else if (!(next in cell)) {
                cell -= (m.pos);
                cell[next] = m.car;
                announce eBridge, (car = m.car, pos = next, onBridge = true);
                send m.car, eMoved, (pos = next, onBridge = true);
                Wake();
            } else {
                send m.car, eMoved, (pos = m.pos, onBridge = true);
            }
        }
    }
    fun Wake() {
        if (!trying && sizeof(queue) > 0) {
            trying = true;
            send this, eTryEnter;
        }
    }
}

Lemma setup {
    invariant ends: startPos() < startBridge() && startBridge() <= endBridge() && endBridge() < endPos();
    invariant one_bridge: bridge() is Bridge && forall (b: Bridge) :: b == bridge();
}
Lemma routing {
    invariant arrive_to: forall (e: eArrive, m: machine) :: sent e && e targets m ==> m is Bridge && e.car is Car;
    invariant move_to: forall (e: eMove, m: machine) :: sent e && e targets m ==> m is Bridge && e.car is Car;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Car;
    invariant entered_to: forall (e: eEntered, m: machine) :: sent e && e targets m ==> m is Car;
    invariant moved_to: forall (e: eMoved, m: machine) :: sent e && e targets m ==> m is Car;
    invariant try_to: forall (e: eTryEnter, m: machine) :: sent e && e targets m ==> m is Bridge;
    invariant queued: forall (b: Bridge, i: int) :: !(b is Start) && 0 <= i && i < sizeof(b.queue) ==> b.queue[i] is Car;
    invariant on_cells: forall (b: Bridge, k: int) :: !(b is Start) && k in b.cell ==> b.cell[k] is Car;
}
// One eTryEnter at a time, sent only with a car queued, which only it takes off
Lemma trying {
    invariant try_queue: forall (e: eTryEnter) :: inflight e ==> !(bridge() is Start) && bridge().trying &&
        sizeof(bridge().queue) > 0;
    invariant one_try: forall (e: eTryEnter, f: eTryEnter) :: inflight e && inflight f ==> e == f;
}
// A car on the bridge has one request or answer on its way, carrying the cell the bridge holds it on
Lemma requests {
    invariant move_on: forall (e: eMove) :: inflight e ==> !(bridge() is Start) && e.pos in bridge().cell &&
        bridge().cell[e.pos] == e.car && e.car is Crossing;
    invariant entered_on: forall (e: eEntered, c: Car) :: inflight e && e targets c ==> !(bridge() is Start) &&
        e.pos in bridge().cell && bridge().cell[e.pos] == c && c is Waiting;
    invariant moved_on: forall (e: eMoved, c: Car) :: inflight e && e targets c ==> c is Crossing &&
        (e.onBridge ==> !(bridge() is Start) && e.pos in bridge().cell && bridge().cell[e.pos] == c) &&
        (!e.onBridge && !(bridge() is Start) ==> forall (k: int) :: k in bridge().cell ==> bridge().cell[k] != c);
    invariant driving_off: forall (c: Car, b: Bridge, k: int) :: (c is Start || c is Driving) && !(b is Start) &&
        k in b.cell ==> b.cell[k] != c;
    invariant one_move: forall (e: eMove, f: eMove) :: inflight e && inflight f && e.car == f.car ==> e == f;
    invariant one_moved: forall (e: eMoved, f: eMoved, c: Car) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant one_entered: forall (e: eEntered, f: eEntered, c: Car) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant move_or_moved: forall (e: eMove, f: eMoved) :: inflight e && inflight f ==> !(f targets e.car);
    invariant one_cell: forall (b: Bridge, k: int, j: int) :: !(b is Start) && k in b.cell && j in b.cell &&
        b.cell[k] == b.cell[j] ==> k == j;
}
// A waiting car is on its way to the queue, in it once, or let on
Lemma queueing {
    invariant arrive_waiting: forall (e: eArrive) :: inflight e ==> e.car is Waiting;
    invariant arrive_unqueued: forall (e: eArrive, b: Bridge, i: int) :: inflight e && !(b is Start) && 0 <= i &&
        i < sizeof(b.queue) ==> b.queue[i] != e.car;
    invariant arrive_off: forall (e: eArrive, b: Bridge, k: int) :: inflight e && !(b is Start) && k in b.cell ==>
        b.cell[k] != e.car;
    invariant one_arrive: forall (e: eArrive, f: eArrive) :: inflight e && inflight f && e.car == f.car ==> e == f;
    invariant arrive_entered: forall (e: eArrive, f: eEntered) :: inflight e && inflight f ==> !(f targets e.car);
    invariant queue_waiting: forall (b: Bridge, i: int) :: !(b is Start) && 0 <= i && i < sizeof(b.queue) ==>
        b.queue[i] is Waiting && (forall (k: int) :: k in b.cell ==> b.cell[k] != b.queue[i]) &&
        (forall (f: eEntered) :: inflight f ==> !(f targets b.queue[i]));
    invariant queue_once: forall (b: Bridge, i: int, j: int) :: !(b is Start) && 0 <= i && i < sizeof(b.queue) &&
        0 <= j && j < sizeof(b.queue) && b.queue[i] == b.queue[j] ==> i == j;
}
// TypeOK: every car is on the road, and so is every position a message carries
Theorem TypeOK {
    invariant car_pos: forall (c: Car) :: !(c is Start) ==> startPos() <= c.pos && c.pos <= endPos();
    invariant entered_pos: forall (e: eEntered) :: inflight e ==> InBridge(e.pos);
    invariant moved_pos: forall (e: eMoved) :: inflight e ==> startPos() <= e.pos && e.pos <= endPos();
    invariant move_pos: forall (e: eMove) :: inflight e ==> InBridge(e.pos);
}
// Invariants: one car a cell (the bridge's map), so no more cars than cells; the bridge's cells hold cars of one way
Theorem Invariants {
    invariant on_bridge: forall (b: Bridge, k: int) :: !(b is Start) && k in b.cell ==> InBridge(k);
    invariant one_way: forall (b: Bridge, k: int) :: !(b is Start) && k in b.cell ==> right(b.cell[k]) == b.dir;
}

// MC.cfg: INVARIANT Invariants, PROPERTIES CarsInBridgeExitBridge CarsEnterBridge, for two cars each way, a road of 8
// and a bridge of 2; here any. Invariants is proved as the bridge's cells show it (a car's own pos lags while it
// waits for an answer); the two properties are PTst's specs, which also check Invariants on the cars' moves.
Proof MC_cfg {
    prove setup, routing, trying, requests, queueing, TypeOK, Invariants;
}
