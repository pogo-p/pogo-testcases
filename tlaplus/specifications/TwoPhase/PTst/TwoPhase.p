// The two sides and any action on data of two values
// check: exhaustive ints=0..1
machine Main {
    start state Init {
        entry { new Producer(); new Consumer(); }
    }
}

// Each action is answered by the other side's
spec Progress observes eActed {
    start hot state Producing {
        on eActed do (m: (by: tSide, before: int, after: int)) {
            assert m.by == PRODUCER, "out of turn";
            goto Consuming;
        }
    }
    cold state Consuming {
        on eActed do (m: (by: tSide, before: int, after: int)) {
            assert m.by == CONSUMER, "out of turn";
            goto Producing;
        }
    }
}

test tcTwoPhase [main=Main]: assert Alternate, Progress in { Main, Producer, Consumer };
