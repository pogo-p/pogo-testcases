// ABCorrectness.cfg's world: a Sender and a Receiver, Data any subset of 0..1 that isn't empty (TLA's {d1, d2}), the
// bits starting at 0 or 1. Received checks TypeInv's sent and rcvd and, for ABCFairness, that each value sent is taken
// and acked.
// check: exhaustive max-steps=30 ints=0..1
machine Main {
    start state Init {
        entry {
            new Sender();
            new Receiver();
        }
    }
}

// What ABCSpec is for: a value sent is received, as it was sent, and acked before the next is sent (ABCFairness: both
// happen)
spec Received observes eSent, eRcvd, eAcked {
    var d: int;
    start cold state Idle {
        on eSent do (m: (d: int)) {
            assert m.d in Data(), "a value not in Data sent";
            d = m.d;
            goto Carrying;
        }
        on eRcvd do { assert false, "a value received that wasn't sent"; }
        on eAcked do { assert false, "acked with nothing sent"; }
    }
    hot state Carrying {
        on eSent do { assert false, "a value sent before the last was received"; }
        on eRcvd do (m: (d: int)) {
            assert m.d == d, "a value received that wasn't sent";
            goto Acking;
        }
        on eAcked do { assert false, "acked before it was received"; }
    }
    hot state Acking {
        on eSent do { assert false, "a value sent before the last was acked"; }
        on eRcvd do { assert false, "a value received twice"; }
        on eAcked goto Idle;
    }
}

test tcABCorrectness [main=Main]: assert Received in { Main, Sender, Receiver };
