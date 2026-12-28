// DiningPhilosophersPCal.tla as P: a Philosopher machine per seat, around a table of 2 or more, each passing a fork
// to a neighbour as an eFork message. Only a fork's holder writes it in PCal (holder := neighbour), so the fork is a
// token: its holder keeps whether it holds it and whether it is clean, and a fork on its way is nobody's. The payload
// names the side the fork is on for the receiver. The process's pc and hungry are the P states: Hungry (Loop, hungry),
// Sated (Loop, not hungry), Eating (Eat) and Thinking (Think); each PCal label's step is a self-sent event. At the
// start the first philosopher holds both its forks and every other philosopher its left one, all dirty.

event eLoop;                    // Loop: hand on a dirty fork, then eat if both are held and clean
event eEat: (p: Philosopher);   // Eat
event eThink: (p: Philosopher); // Think
event eFork: (right: bool);     // a fork, now clean, for the receiver's right or left

// The table: next(p) sits at p's right and prev(p) at its left; one() is philosopher 1, and seat(p) is p - 1, which
// makes it one table: a second ring, without philosopher 1, would start with every fork on its left and deadlock
pure next(p: Philosopher): Philosopher;
pure prev(p: Philosopher): Philosopher;
pure one(): Philosopher;
pure seat(p: Philosopher): int;
init-condition forall (p: Philosopher) :: next(p) != p && next(p) is Philosopher && prev(p) is Philosopher;
init-condition forall (p: Philosopher) :: next(prev(p)) == p && prev(next(p)) == p;
init-condition one() is Philosopher && seat(one()) == 0;
init-condition forall (p: Philosopher) :: seat(p) >= 0 && (next(p) == one() || seat(next(p)) == seat(p) + 1);

machine Philosopher {
    var hasLeft: bool;
    var hasRight: bool;
    var leftClean: bool;
    var rightClean: bool;

    start state Start {
        entry {
            hasLeft = this != next(one());
            hasRight = this == one();
            send this, eLoop;
            goto Hungry;
        }
    }
    state Hungry {
        on eLoop do {
            GiveDirty();
            if (hasLeft && hasRight && leftClean && rightClean) {
                send this, eEat, (p = this,);
                goto Eating;
            }
            send this, eLoop;
        }
        on eFork do Take;
    }
    state Eating {
        on eEat do (m: (p: Philosopher)) {
            leftClean = false;
            rightClean = false;
            send this, eLoop;
            goto Sated;
        }
    }
    state Sated {
        on eLoop do {
            GiveDirty();
            send this, eThink, (p = this,);
            goto Thinking;
        }
    }
    state Thinking {
        on eThink do (m: (p: Philosopher)) {
            send this, eLoop;
            goto Hungry;
        }
        on eFork do Take;
    }

    // a dirty fork goes to the neighbour sharing it, the left one first
    fun GiveDirty() {
        if (hasLeft && !leftClean) {
            hasLeft = false;
            send prev(this), eFork, (right = true,);
        } else if (hasRight && !rightClean) {
            hasRight = false;
            send next(this), eFork, (right = false,);
        }
    }
    fun Take(m: (right: bool)) {
        if (m.right) {
            hasRight = true;
            rightClean = true;
        } else {
            hasLeft = true;
            leftClean = true;
        }
    }
}

// Whether p holds its left or right fork, the start's holdings until it starts
pure holdsLeft(p: Philosopher): bool = (p is Start && p != next(one())) || (!(p is Start) && p.hasLeft);
pure holdsRight(p: Philosopher): bool = (p is Start && p == one()) || (!(p is Start) && p.hasRight);
// A fork on its way to p's left or right
pure toLeft(p: Philosopher): bool = exists (e: eFork) :: inflight e && e targets p && !e.right;
pure toRight(p: Philosopher): bool = exists (e: eFork) :: inflight e && e targets p && e.right;

Lemma table {
    invariant ring: forall (p: Philosopher) :: next(p) != p && next(p) is Philosopher && prev(p) is Philosopher;
    invariant back: forall (p: Philosopher) :: next(prev(p)) == p && prev(next(p)) == p;
    invariant first: one() is Philosopher;
}
Lemma routing {
    invariant fork_to: forall (e: eFork, p: machine) :: sent e && e targets p ==> p is Philosopher;
    invariant loop_to: forall (e: eLoop, p: machine) :: inflight e && e targets p ==> p is Hungry || p is Sated;
    invariant eat_to: forall (e: eEat, p: machine) :: inflight e && e targets p ==> e.p == p && p is Eating;
    invariant think_to: forall (e: eThink, p: machine) :: inflight e && e targets p ==> e.p == p && p is Thinking;
    // one step at a time
    invariant one_loop: forall (e: eLoop, g: eLoop, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant one_eat: forall (e: eEat, g: eEat, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant one_think: forall (e: eThink, g: eThink, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
}
// The fork between prev(p) and p is in exactly one place: with p, with prev(p), or on its way to one of them
Lemma forks {
    invariant somewhere: forall (p: Philosopher) :: holdsLeft(p) || holdsRight(prev(p)) || toLeft(p) ||
        toRight(prev(p));
    invariant held_once: forall (p: Philosopher) :: !(holdsLeft(p) && holdsRight(prev(p)));
    invariant left_held: forall (p: Philosopher) :: holdsLeft(p) ==> !toLeft(p) && !toRight(prev(p));
    invariant right_held: forall (p: Philosopher) :: holdsRight(prev(p)) ==> !toLeft(p) && !toRight(prev(p));
    invariant one_way: forall (p: Philosopher) :: !(toLeft(p) && toRight(prev(p)));
    invariant one_fork: forall (e: eFork, g: eFork, p: Philosopher) :: inflight e && inflight g && e targets p &&
        g targets p && e.right == g.right ==> e == g;
    invariant eating: forall (p: Philosopher) :: p is Eating ==> p.hasLeft && p.hasRight;
}
// ExclusiveAccess: philosophers sharing a fork never both eat
Theorem ExclusiveAccess {
    invariant exclusive: forall (p: Philosopher) :: !(p is Eating && next(p) is Eating);
}

// DiningPhilosophersPCal.cfg: INVARIANTS TypeOK ExclusiveAccess, for NP = 5; here any table of 2 or more (with one,
// PCal's philosopher shares a single fork with itself). TypeOK is P's typing. PROPERTY NobodyStarves is PTst's spec.
Proof DiningPhilosophersPCal_cfg {
    prove table, routing, forks, ExclusiveAccess;
}

// APDiningPhilosophersPCal.cfg: the same invariants, for Apalache
Proof APDiningPhilosophersPCal_cfg {
    prove table, routing, forks, ExclusiveAccess;
}
