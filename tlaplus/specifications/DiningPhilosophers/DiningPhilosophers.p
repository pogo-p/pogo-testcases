// DiningPhilosophers.tla as P: a Philosopher machine per seat and a Fork machine per fork, around a table of any size
// of 2 or more. A fork serves one philosopher at a time: a take waits (deferred) while it is held, as TakeLeft and
// TakeRight wait for the fork to be in forks, and ePut gives it back. Odd philosophers take the left fork first, even
// ones the right (TLA's p % 2 is even(p)); a philosopher's P state is what it holds: philosophers[p] is {} while
// Thinking or TakingFirst, its first fork while TakingSecond, both while Eating. TLA's forks are the Free forks. P
// differs: a fork is the philosopher's once the grant reaches it, and Release puts the forks back one message each.

event eHungry; // a philosopher's own step: take its first fork
event eDone: (p: Philosopher); // Release, its own step once eating
event eTake: (p: Philosopher);
event eTaken: (f: Fork);
event ePut;

// The table: next(p) sits at p's right, so p's right fork is next(p)'s left; ids alternate in parity around it but
// for one pair of odd neighbours where the count wraps (N odd)
pure next(p: Philosopher): Philosopher;
pure prev(p: Philosopher): Philosopher;
pure left(p: Philosopher): Fork;
pure even(p: Philosopher): bool;
init-condition forall (p: Philosopher) :: next(p) != p && next(p) is Philosopher && left(p) is Fork;
init-condition forall (p: Philosopher) :: prev(p) is Philosopher && next(prev(p)) == p;
init-condition forall (p: Philosopher, q: Philosopher) :: p != q ==> next(p) != next(q) && left(p) != left(q);
init-condition forall (p: Philosopher) :: even(p) ==> !even(next(p));
init-condition forall (p: Philosopher) :: !even(p) && !even(next(p)) ==> even(next(next(p)));
init-condition exists (p: Philosopher) :: even(p); // philosopher 2

machine Fork {
    var by: Philosopher; // who holds it
    start state Free {
        on eTake do (m: (p: Philosopher)) {
            by = m.p;
            send m.p, eTaken, (f = this,);
            goto Held;
        }
    }
    state Held {
        defer eTake;
        on ePut goto Free;
    }
}

machine Philosopher {
    start state Start {
        entry {
            send this, eHungry;
            goto Thinking;
        }
    }
    state Thinking {
        on eHungry do {
            if (even(this)) {
                send left(next(this)), eTake, (p = this,);
            } else {
                send left(this), eTake, (p = this,);
            }
            goto TakingFirst;
        }
    }
    state TakingFirst { // TakeRight if even, TakeLeft if odd
        on eTaken do (m: (f: Fork)) {
            if (even(this)) {
                send left(this), eTake, (p = this,);
            } else {
                send left(next(this)), eTake, (p = this,);
            }
            goto TakingSecond;
        }
    }
    state TakingSecond { // the other
        on eTaken do (m: (f: Fork)) {
            send this, eDone, (p = this,);
            goto Eating;
        }
    }
    state Eating { // Release
        on eDone do (m: (p: Philosopher)) {
            send left(this), ePut;
            send left(next(this)), ePut;
            send this, eHungry;
            goto Thinking;
        }
    }
}

pure right(p: Philosopher): Fork = left(next(p));
// the fork p takes first, and the one it takes second
pure firstOf(p: Philosopher, f: machine): bool = (even(p) && f == right(p)) || (!even(p) && f == left(p));
pure secondOf(p: Philosopher, f: machine): bool = (even(p) && f == left(p)) || (!even(p) && f == right(p));
pure granted(p: Philosopher, f: machine): bool = exists (e: eTaken) :: inflight e && e targets p && e.f == f;
// p holds f by the fork's account: granted, kept, or eating with it
pure holds(p: Philosopher, f: machine): bool =
    (firstOf(p, f) && ((p is TakingFirst && granted(p, f)) || p is TakingSecond || p is Eating)) ||
    (secondOf(p, f) && ((p is TakingSecond && granted(p, f)) || p is Eating));
pure putting(f: Fork): bool = exists (e: ePut) :: inflight e && e targets f;

// The table, as the init conditions say; pure functions never change
Lemma table {
    invariant ring: forall (p: Philosopher) :: next(p) != p && next(p) is Philosopher && left(p) is Fork;
    invariant distinct: forall (p: Philosopher, q: Philosopher) :: p != q ==> next(p) != next(q) && left(p) != left(q);
    invariant alternate: forall (p: Philosopher) :: even(p) ==> !even(next(p));
    invariant one_wrap: forall (p: Philosopher) :: !even(p) && !even(next(p)) ==> even(next(next(p)));
    invariant some_even: exists (p: Philosopher) :: even(p);
    invariant back: forall (p: Philosopher) :: prev(p) is Philosopher && next(prev(p)) == p;
}
// Takes go to the fork a philosopher waits for, grants back to it, puts to its forks; its own steps to itself
Lemma routing {
    invariant take_to: forall (e: eTake, f: machine) :: sent e && e targets f ==> e.p is Philosopher && f is Fork &&
        (f == left(e.p) || f == right(e.p));
    invariant taken_to: forall (e: eTaken, p: machine) :: sent e && e targets p ==> p is Philosopher && e.f is Fork;
    invariant put_to: forall (e: ePut, f: machine) :: sent e && e targets f ==> f is Fork;
    invariant hungry_to: forall (e: eHungry, p: machine) :: inflight e && e targets p ==> p is Philosopher &&
        p is Thinking;
    invariant done_to: forall (e: eDone, p: machine) :: inflight e && e targets p ==> p is Philosopher && p is Eating;
    invariant thinking: forall (p: Philosopher) :: p is Thinking ==> exists (e: eHungry) :: inflight e && e targets p;
    invariant eating: forall (p: Philosopher) :: p is Eating ==> exists (e: eDone) :: inflight e && e targets p;
    invariant one_hungry: forall (e: eHungry, f: eHungry, p: Philosopher) :: inflight e && inflight f &&
        e targets p && f targets p ==> e == f;
    invariant one_done: forall (e: eDone, f: eDone, p: Philosopher) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
}
// A philosopher waits for one fork at a time: its take is on its way or held back, or the grant is
Lemma one_at_a_time {
    invariant take_waits: forall (e: eTake, f: Fork) :: inflight e && e targets f ==>
        (e.p is TakingFirst && firstOf(e.p, f)) || (e.p is TakingSecond && secondOf(e.p, f));
    invariant take_one: forall (e: eTake, g: eTake) :: inflight e && inflight g && e.p == g.p ==> e == g;
    invariant taken_waits: forall (e: eTaken, p: Philosopher) :: inflight e && e targets p ==>
        (p is TakingFirst && firstOf(p, e.f)) || (p is TakingSecond && secondOf(p, e.f));
    invariant taken_one: forall (e: eTaken, g: eTaken, p: Philosopher) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant take_or_taken: forall (e: eTake, g: eTaken) :: inflight e && inflight g ==> !(g targets e.p);
    invariant waiting: forall (p: Philosopher, f: Fork) :: ((p is TakingFirst && firstOf(p, f)) ||
        (p is TakingSecond && secondOf(p, f))) ==> granted(p, f) || exists (e: eTake) :: inflight e && e.p == p;
}
// TLA's Inv: a held fork is with the philosopher it was given to, or on its way back; nobody else holds it
Theorem Holders {
    invariant held_by: forall (f: Fork) :: f is Held ==> f.by is Philosopher && (putting(f) || holds(f.by, f));
    invariant holds_held: forall (p: Philosopher, f: Fork) :: holds(p, f) ==> f is Held && f.by == p && !putting(f);
    invariant put_held: forall (f: Fork) :: putting(f) ==> f is Held;
    invariant put_one: forall (e: ePut, g: ePut, f: Fork) :: inflight e && inflight g && e targets f &&
        g targets f ==> e == g;
    invariant granted_held: forall (e: eTaken, p: Philosopher) :: inflight e && e targets p ==>
        e.f is Held && e.f.by == p && !putting(e.f);
}
// p can take a step, or the fork it waits for can: it is free, or its put is on the way
pure canGo(p: Philosopher): bool = p is Start || p is Thinking || p is Eating ||
    (exists (e: eTaken) :: inflight e && e targets p) ||
    (exists (f: Fork) :: ((p is TakingFirst && firstOf(p, f)) || (p is TakingSecond && secondOf(p, f))) &&
        (f is Free || putting(f)));
// p waits for its right fork
pure waitsRight(p: Philosopher): bool = (even(p) && p is TakingFirst) || (!even(p) && p is TakingSecond);

// Why no deadlock, in each state: a fork someone waits for is held by the neighbour it is shared with, which can go
// unless it is an odd one waiting for its own right fork in turn; no two even philosophers sit side by side, and two
// odd ones are followed by an even one, so that ends within three seats
Lemma chain {
    invariant right_chain: forall (p: Philosopher) :: waitsRight(p) ==>
        canGo(p) || canGo(next(p)) || (!even(next(p)) && waitsRight(next(p)));
    invariant left_wait: forall (p: Philosopher) :: even(p) && p is TakingSecond ==> canGo(p) || canGo(prev(p));
}
// NoDeadlock (ENABLED Next): some philosopher or fork can take a step
Theorem NoDeadlock {
    invariant someone: exists (p: Philosopher) :: canGo(p);
}
// So a philosopher has not started yet, or some event's machine takes it now: not all are takes a held fork holds back
Theorem Enabled {
    invariant enabled: (exists (p: Philosopher) :: p is Start) ||
        exists (e: event, m: machine) :: inflight e && e targets m && !(e is eTake && m is Held);
}

// DiningPhilosophers.cfg: INVARIANTS TypeOK NoDeadlock, for N = 5; here any table. TypeOK is P's typing. PROPERTIES
// NoLivelock and NoStarvation are PTst's spec.
Proof DiningPhilosophers_cfg {
    prove table, routing, one_at_a_time, Holders;
    // of each state, from the invariants of that state
    prove chain using table, routing, one_at_a_time, Holders;
    prove NoDeadlock using table, chain;
    prove Enabled using routing, one_at_a_time, Holders, NoDeadlock;
}

// DiningPhilosophers_anim.cfg: Spec with an animation; what TLC checks there is deadlock, NoDeadlock above
Proof DiningPhilosophers_anim_cfg {
    prove table, routing, one_at_a_time, Holders;
    prove chain using table, routing, one_at_a_time, Holders;
    prove NoDeadlock using table, chain;
    prove Enabled using routing, one_at_a_time, Holders, NoDeadlock;
}

// DiningPhilosophers_proof.tla: Inv (Phases, OnTable, Exclusive) is Holders, DeadlockFreedom NoDeadlock. Not proved:
// StarvationFreedom and LivelockFreedom (<>), which P proofs can't state: PTst's spec checks them.
Proof DiningPhilosophers_proof {
    prove table, routing, one_at_a_time, Holders;
    prove chain using table, routing, one_at_a_time, Holders;
    prove NoDeadlock using table, chain;
    prove Enabled using routing, one_at_a_time, Holders, NoDeadlock;
}

// DiningPhilosophers_stats.cfg: not translated: it measures how many philosophers eat in TLC's random runs and checks
// nothing
