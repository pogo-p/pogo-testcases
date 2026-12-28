// ChangRoberts.tla as P: Chang and Roberts' leader election on a unidirectional ring, one Node machine per node on a
// ring of any size. An initiator sends its own id to its right neighbour; a candidate forwards a smaller id (and
// loses), swallows a larger one, and wins on its own; a node that lost forwards everything. A message carries the
// node it is the id of (ids are distinct, so that names the id). TLA's msgs[n] are the eElect events in flight to n,
// its state the node's P state (a non-initiator is lost from the start), its pc n0 the Start state. P differs: an
// event is consumed once where TLA's msgs[n] is a set (no id travels twice, so the same runs). Rings of 2 nodes or
// more (right(x) != x): TLA's N = 1 isn't covered. The reference for idiomatic translations: a machine per role, an
// event per message, P states for pc, the ring as relational pures restated as a proved Lemma, finite-model facts
// as init conditions that say so.

event eElect: (origin: Node);
event eWon: (leader: Node); // told to specs

// Id: distinct naturals
pure id(n: Node): int;
init-condition forall (x: Node, y: Node) :: x != y ==> id(x) != id(y);

// the ring (P's tutorial 3_RingLeaderVerification): right(x) is x's successor, btw(x, y, z) says y is passed going
// right from x to z. Over Node, not machine, which includes null: in the ring yet no one's right, as in no finite world
pure btw(x: Node, y: Node, z: Node): bool;
init-condition forall (w: Node, x: Node, y: Node, z: Node) ::
    (btw(w, x, y) && btw(w, y, z)) ==> btw(w, x, z);
init-condition forall (x: Node, y: Node, z: Node) :: btw(x, y, z) ==> !btw(x, z, y);
init-condition forall (x: Node, y: Node, z: Node) ::
    btw(x, y, z) || btw(x, z, y) || x == y || x == z || y == z;
init-condition forall (x: Node, y: Node, z: Node) :: btw(x, y, z) ==> btw(y, z, x);
pure right(x: Node): Node;
init-condition forall (x: Node) :: x != right(x) && right(x) is Node;
init-condition forall (x: Node, y: Node) :: (x != y && y != right(x)) ==> btw(x, right(x), y);
init-condition forall (x: Node, y: Node) :: !btw(x, y, right(x));

// Init conditions hold at the start; pure functions never change, so they hold throughout, proved as a lemma
Lemma ring {
    invariant ids: forall (x: Node, y: Node) :: x != y ==> id(x) != id(y);
    invariant btw_trans: forall (w: Node, x: Node, y: Node, z: Node) ::
        (btw(w, x, y) && btw(w, y, z)) ==> btw(w, x, z);
    invariant btw_asym: forall (x: Node, y: Node, z: Node) :: btw(x, y, z) ==> !btw(x, z, y);
    invariant btw_total: forall (x: Node, y: Node, z: Node) ::
        btw(x, y, z) || btw(x, z, y) || x == y || x == z || y == z;
    invariant btw_rot: forall (x: Node, y: Node, z: Node) :: btw(x, y, z) ==> btw(y, z, x);
    invariant right_other: forall (x: Node) :: x != right(x) && right(x) is Node;
    invariant right_next: forall (x: Node, y: Node) :: (x != y && y != right(x)) ==> btw(x, right(x), y);
    invariant right_adjacent: forall (x: Node, y: Node) :: !btw(x, y, right(x));
}

// TLA's initiator, fixed in Init: any nodes
pure initiator(n: Node): bool;

machine Node {
    // n0: an initiator sends its id; messages wait until this step, as n1 needs pc = "n1"
    start state Start {
        defer eElect;
        entry {
            if (initiator(this)) {
                send right(this), eElect, (origin = this,);
                goto Cand;
            }
            goto Lost;
        }
    }
    // n1, state = "cand"
    state Cand {
        on eElect do (m: (origin: Node)) {
            if (id(m.origin) < id(this)) {
                send right(this), eElect, m;
                goto Lost;
            } else if (m.origin == this) {
                announce eWon, (leader = this,);
                goto Won;
            }
        }
    }
    // n1, state = "won": as a candidate, its own id can't come back twice
    state Won {
        on eElect do (m: (origin: Node)) {
            if (id(m.origin) < id(this)) {
                send right(this), eElect, m;
                goto Lost;
            }
        }
    }
    // n1, state = "lost": forward
    state Lost {
        on eElect do (m: (origin: Node)) {
            send right(this), eElect, m;
        }
    }
}

// state[n] = "lost": a non-initiator is lost from Init, before its n0 step
pure lost(n: Node): bool = n is Lost || (n is Start && !initiator(n));
// the initiator with the smallest id
pure least(n: Node): bool = initiator(n) && forall (m: Node) :: initiator(m) ==> id(n) <= id(m);

// The ring is finite, so some initiator has the smallest id (or there is none)
init-condition (exists (l: Node) :: least(l)) || forall (m: Node) :: !initiator(m);

// Correctness: a winner is an initiator, every other node lost, and every other initiator has a larger id
Theorem Correctness {
    invariant correctness: forall (n: Node, m: Node) :: n is Won ==>
        initiator(n) && (m != n ==> lost(m) && (initiator(m) ==> id(m) > id(n)));
}
// Why: a message comes from an initiator that sent it, every node it passed lost, and the least initiator never loses
Theorem Strengthen {
    // is Node: the ring's facts are over nodes, and pogo doesn't encode a payload's machine type
    invariant origin: forall (e: eElect) :: inflight e ==> e.origin is Node && initiator(e.origin) && !(e.origin is Start);
    invariant passed: forall (e: eElect, x: Node, y: Node) :: inflight e && e targets x && y != e.origin &&
        (btw(e.origin, y, x) || x == e.origin) ==> lost(y);
    invariant followers: forall (n: Node) :: !initiator(n) ==> lost(n);
    invariant least_msgs: forall (e: eElect, n: Node) :: inflight e && initiator(n) && id(e.origin) < id(n) ==>
        !least(n);
    invariant least_stays: forall (n: Node) :: least(n) ==> !lost(n);
    invariant won_initiator: forall (n: Node) :: (n is Cand || n is Won) ==> initiator(n);
    invariant least_exists: (exists (l: Node) :: least(l)) || forall (m: Node) :: !initiator(m);
}

// MCChangRoberts.cfg: INVARIANTS TypeOK Correctness for N = 3, Id = <<1, 2, 3>>; here for any ring and distinct
// ids. TypeOK is P's typing. Not translated: PROPERTY Liveness (<>), which P proofs can't state.
Proof MCChangRoberts_cfg {
    prove ring;
    prove Strengthen using ring;
    prove Correctness using ring, Strengthen;
}

// APChangRoberts.cfg (Apalache): INVARIANTS TypeOK Correctness for Id = <<3, 1, 2>>: any ids, as above.
Proof APChangRoberts_cfg {
    prove ring;
    prove Strengthen using ring;
    prove Correctness using ring, Strengthen;
}
