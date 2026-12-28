// The world of AsynchInterface.cfg and Channel.cfg: one Sender and one Receiver, Data any subset of 0..2 that isn't
// empty (TLA's {d1, d2, d3}), rdy starting at 0 or 1. Delivery checks TypeInvariant's val and the handshake.
// check: exhaustive max-steps=24 ints=0..2
machine Main {
    start state Init {
        entry {
            new Sender();
            new Receiver();
        }
    }
}

test tcChannel [main=Main]: assert Delivery in { Main, Sender, Receiver };
