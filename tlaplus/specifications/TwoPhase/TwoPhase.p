// TwoPhase.tla as P: the two-phase handshake, by which a Producer and a Consumer take turns to act on some data, the
// Producer first. Each drives a wire, p or c, and tells the other of each change; the data goes with it, as it is the
// other's to act on from then on. TLA's guards p = c and p # c are the messages: a side acts when it hears that the other
// did. XInit is initial(), and XAct two functions, produce and consume. Alternate.tla is the spec machine Alternate, told of each action:
// it takes a step of its own at each, and asserts that it is one it allows.

enum tSide { PRODUCER, CONSUMER }

event eProduced: (p: int, x: int);
event eConsumed: (c: int, x: int);
event eActed: (by: tSide, before: int, after: int); // told to specs: the data before and after

pure producer(): Producer;
pure consumer(): Consumer;
pure initial(): int;
pure produce(x: int): int;
pure consume(x: int): int;
init-condition producer() is Producer && consumer() is Consumer;
init-condition forall (m: Producer) :: m == producer(); // one
init-condition forall (m: Consumer) :: m == consumer();

machine Producer {
    var p: int;
    start state Start {
        entry { Act(initial()); }
    }
    state Waiting {
        on eConsumed do (m: (c: int, x: int)) { Act(m.x); }
    }

    fun Act(x: int) { // ProducerStep
        announce eActed, (by = PRODUCER, before = x, after = produce(x));
        p = 1 - p;
        send consumer(), eProduced, (p = p, x = produce(x));
        goto Waiting;
    }
}
init-condition producer().p == 0;

machine Consumer {
    var c: int;
    start state Waiting {
        on eProduced do (m: (p: int, x: int)) { // ConsumerStep
            announce eActed, (by = CONSUMER, before = m.x, after = consume(m.x));
            c = 1 - c;
            send producer(), eConsumed, (c = c, x = consume(m.x));
        }
    }
}
init-condition consumer().c == 0;

// Alternate.tla: action 0 when v is 0, action 1 when it is 1, v flipping each time. started is for XInit.
spec Alternate observes eActed {
    var v: int;
    var x: int;
    var started: bool;
    start state Acting {
        on eActed do (m: (by: tSide, before: int, after: int)) {
            assert (m.by == PRODUCER) == (v == 0), "out of turn";
            assert m.before == x || (!started && m.before == initial()), "acted on other data";
            assert m.after == produce(m.before) || m.by == CONSUMER, "another action";
            assert m.after == consume(m.before) || m.by == PRODUCER, "another action";
            started = true;
            x = m.after;
            v = 1 - v;
        }
    }
}
init-condition Alternate.v == 0 && !Alternate.started;

Lemma routing {
    invariant sides: producer() is Producer && consumer() is Consumer;
    invariant one_producer: forall (m: Producer) :: m == producer();
    invariant one_consumer: forall (m: Consumer) :: m == consumer();
    invariant produced_to: forall (e: eProduced, m: machine) :: sent e && e targets m ==> m == consumer();
    invariant consumed_to: forall (e: eConsumed, m: machine) :: sent e && e targets m ==> m == producer();
}
// One message is on its way at a time, carrying the wire's level and the data
Lemma turn {
    invariant one_produced: forall (e: eProduced, f: eProduced) :: inflight e && inflight f ==> e == f;
    invariant one_consumed: forall (e: eConsumed, f: eConsumed) :: inflight e && inflight f ==> e == f;
    invariant not_both: forall (e: eProduced, f: eConsumed) :: !(inflight e && inflight f);
    invariant begin: producer() is Start ==> producer().p == 0 && consumer().c == 0 && !Alternate.started &&
        (forall (e: eProduced) :: !inflight e) && (forall (e: eConsumed) :: !inflight e);
    invariant started: producer() is Waiting ==> Alternate.started;
    invariant produced: forall (e: eProduced) :: inflight e ==> producer() is Waiting && e.p == producer().p &&
        producer().p != consumer().c && e.x == Alternate.x;
    invariant consumed: forall (e: eConsumed) :: inflight e ==> producer() is Waiting && e.c == consumer().c &&
        producer().p == consumer().c && e.x == Alternate.x;
}
// Inv, and the refinement mapping vBar == (p + c) % 2
Theorem Implementation {
    invariant p_bit: producer().p == 0 || producer().p == 1;
    invariant c_bit: consumer().c == 0 || consumer().c == 1;
    invariant vbar: Alternate.v == 0 || Alternate.v == 1;
    invariant mapping: (Alternate.v == 0) == (producer().p == consumer().c);
}

// MCTwoPhase.cfg: INVARIANT Inv, for actions that change nothing; here any
Proof MCTwoPhase_cfg {
    // one command: Alternate's asserts are checked in each, and hold only with all of these
    prove routing, turn, Implementation;
}

// TwoPhase_proof.tla: the theorem Implementation, Spec => A!Spec
Proof TwoPhase_proof {
    prove routing, turn, Implementation;
}
// TwoPhase.tla: not translated: the same theorem, which TwoPhase_proof above proves.
