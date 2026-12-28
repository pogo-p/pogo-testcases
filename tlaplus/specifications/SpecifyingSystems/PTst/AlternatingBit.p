// MCAlternatingBit.cfg's world: a Sender and a Receiver, Data any subset of 0..1 that isn't empty (TLA's {d1, d2}),
// any start values, two values sent and one entry lost by each taker at most. ABC checks ABCSpec's steps; Delivered
// is SentLeadsToRcvd and ABCFairness, hot until the value sent is received and acked. Sampled: exhaustive runs are cut
// while the Sender still resends, so they don't tell a lost liveness.
// check: schedules=1000 ints=0..2
init-condition rounds() == 2 && losses() == 1 && !(2 in Data());
machine Main {
    start state Init {
        entry {
            new Sender();
            new Receiver();
        }
    }
}

// SentLeadsToRcvd: (sent = d) /\ (sBit # sAck) ~> (rcvd = d); ABCFairness: then CRcvAck, sAck = sBit again
spec Delivered observes eSnd, eTake, eAckTake {
    var bit: int;
    var d: int;
    var took: bool;
    start cold state Idle {
        on eSnd do (m: (bit: int, d: int)) {
            bit = m.bit;
            d = m.d;
            took = false;
            goto Sending;
        }
        ignore eTake, eAckTake;
    }
    hot state Sending {
        on eSnd do { assert false, "a new value before the last was acked"; }
        on eTake do (m: (bit: int, d: int)) {
            if (m.bit == bit) {
                assert m.d == d, "a value taken that wasn't sent";
                took = true;
            }
        }
        on eAckTake do (m: (bit: int)) {
            if (m.bit == bit) {
                assert took, "acked before it was taken";
                goto Idle;
            }
        }
    }
}

test tcAlternatingBit [main=Main]: assert ABC, Delivered in { Main, Sender, Receiver };
