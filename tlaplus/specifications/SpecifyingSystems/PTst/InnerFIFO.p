// The world of MCInnerFIFO.cfg: a Sender, the Buffer and a Receiver, Message any subset of 0..2 that isn't empty (TLA's
// {m1, m2, m3}), both channels' rdy starting at 0 or 1. Fifo checks the order and Message; max-steps bounds q as qLen.
// check: exhaustive max-steps=40 ints=0..2
machine Main {
    start state Init {
        entry {
            new Sender();
            new Buffer();
            new Receiver();
        }
    }
}

test tcInnerFIFO [main=Main]: assert Fifo in { Main, Sender, Buffer, Receiver };
