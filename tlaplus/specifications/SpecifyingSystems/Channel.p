// Channel.tla and AsynchInterface.tla as P: a Sender hands values of Data to a Receiver over a two-phase handshake.
// TLA's wires are split by who drives them: the Sender holds val and rdy, the Receiver ack (AsynchInterface's three
// variables are Channel's chan.val, chan.rdy, chan.ack, so one program covers both). Send and Rcv read the other
// party's wire, so each change travels as a message: eVal carries val and the flipped rdy, eAck the flipped ack, and
// each party waits for the other's in a P state. Send is the Sender's own step, eSend. P differs: the Sender learns
// that ack changed one message after Rcv, a stutter in between where TLA's Send is already enabled.

event eVal: (val: int, rdy: int); // Send: val' and rdy'
event eAck: (ack: int);           // Rcv: ack'
event eSend;                      // the Sender's own step
event eSent: (val: int);          // told to Delivery
event eRcvd: (val: int);

pure Data(): set[int];
init-condition sizeof(Data()) > 0; // Init's val \in Data
pure rdy0(): int;                  // Init's rdy, and ack = rdy
init-condition rdy0() == 0 || rdy0() == 1;
pure sender(): Sender;
pure receiver(): Receiver;
init-condition sender() is Sender && forall (s: Sender) :: s == sender();
init-condition receiver() is Receiver && forall (r: Receiver) :: r == receiver();

machine Sender {
    var val: int;
    var rdy: int;
    start state Start {
        entry {
            val = choose(Data());
            rdy = rdy0();
            send this, eSend;
            goto Ready;
        }
    }
    state Ready { // rdy = ack
        on eSend do {
            val = choose(Data());
            rdy = 1 - rdy;
            announce eSent, (val = val,);
            send receiver(), eVal, (val = val, rdy = rdy);
            goto Waiting;
        }
    }
    state Waiting { // until the Receiver's ack equals rdy again
        on eAck do (m: (ack: int)) {
            if (m.ack == rdy) {
                send this, eSend;
                goto Ready;
            }
        }
    }
}

machine Receiver {
    var ack: int;
    start state Start {
        defer eVal;
        entry {
            ack = rdy0();
            goto Listening;
        }
    }
    state Listening { // Rcv: the value read, ack flipped
        on eVal do (m: (val: int, rdy: int)) {
            ack = 1 - ack;
            announce eRcvd, (val = m.val,);
            send sender(), eAck, (ack = ack,);
        }
    }
}

// What the channel is for: each value sent is received, once, before the next is sent
spec Delivery observes eSent, eRcvd {
    var carrying: bool;
    var val: int;
    start state Watching {
        on eSent do (m: (val: int)) {
            assert m.val in Data(), "a value not in Data sent";
            assert !carrying, "a value sent before the last was received";
            carrying = true;
            val = m.val;
        }
        on eRcvd do (m: (val: int)) {
            assert carrying && m.val == val, "a value received that wasn't sent";
            carrying = false;
        }
    }
}
init-condition !Delivery.carrying && Delivery.val == 0;
init-condition forall (s: Sender) :: s.val == 0 && s.rdy == 0;
init-condition forall (r: Receiver) :: r.ack == 0;

// ack, as the Sender's next step would read it, is b: rdy0() until the Receiver started
pure ackIs(b: int): bool = (receiver() is Start && rdy0() == b) || (!(receiver() is Start) && receiver().ack == b);

Lemma setup {
    invariant nonempty: sizeof(Data()) > 0;
    invariant bit0: rdy0() == 0 || rdy0() == 1;
    invariant one_sender: sender() is Sender && forall (s: Sender) :: s == sender();
    invariant one_receiver: receiver() is Receiver && forall (r: Receiver) :: r == receiver();
}
Lemma routing {
    invariant val_to: forall (e: eVal, m: machine) :: sent e && e targets m ==> m == receiver();
    invariant ack_to: forall (e: eAck, m: machine) :: sent e && e targets m ==> m == sender();
    invariant send_to: forall (e: eSend, m: machine) :: sent e && e targets m ==> m == sender();
}
// TypeInvariant: val in Data, rdy and ack bits; the wires' values on their way too
Theorem TypeInvariant {
    invariant val_type: !(sender() is Start) ==> sender().val in Data();
    invariant rdy_type: sender().rdy == 0 || sender().rdy == 1;
    invariant ack_type: receiver().ack == 0 || receiver().ack == 1;
    invariant eval_type: forall (e: eVal) :: sent e ==> e.val in Data() && (e.rdy == 0 || e.rdy == 1);
    invariant eack_type: forall (e: eAck) :: sent e ==> e.ack == 0 || e.ack == 1;
}
// The handshake: rdy # ack exactly while a value is on its way, one message at a time
Theorem Handshake {
    invariant starting: sender() is Start ==> sender().rdy == 0 && ackIs(rdy0()) && !Delivery.carrying &&
        (forall (e: eSend) :: !inflight e) && (forall (e: eVal) :: !inflight e) && (forall (e: eAck) :: !inflight e);
    invariant ready: sender() is Ready ==> ackIs(sender().rdy) && !Delivery.carrying &&
        (forall (e: eVal) :: !inflight e) && (forall (e: eAck) :: !inflight e);
    invariant send_ready: forall (e: eSend, f: eSend) :: inflight e ==> sender() is Ready && (inflight f ==> e == f);
    invariant carrying: !(sender() is Start) ==> Delivery.carrying == !ackIs(sender().rdy);
    invariant val_waiting: forall (e: eVal, f: eVal) :: inflight e ==> sender() is Waiting && e.val == sender().val &&
        e.rdy == sender().rdy && Delivery.carrying && Delivery.val == e.val && (inflight f ==> e == f);
    invariant ack_waiting: forall (e: eAck, f: eAck) :: inflight e ==> sender() is Waiting &&
        e.ack == sender().rdy && ackIs(sender().rdy) && (inflight f ==> e == f);
    invariant val_or_ack: forall (e: eVal, f: eAck) :: !(inflight e && inflight f);
    invariant carried: Delivery.carrying ==> sender() is Waiting && Delivery.val == sender().val &&
        (forall (e: eAck) :: !inflight e);
}

// AsynchInterface.cfg: INVARIANT TypeInvariant for Data = {d1, d2, d3}; here any Data. Handshake is what the channel is
// for, and Delivery's asserts with it.
Proof AsynchInterface_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
// APAsynchInterface.cfg (Apalache): the same for two values
Proof APAsynchInterface_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
// AsynchInterface_proof.tla: TypeCorrect, Spec => []TypeInvariant
Proof AsynchInterface_proof {
    prove setup, routing, TypeInvariant, Handshake;
}
// Channel.cfg: INVARIANT TypeInvariant for Data = {d1, d2, d3}; here any Data
Proof Channel_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
// Channel_proof.tla, the same in AsynchronousInterface, FIFO and Composing: TypeCorrect, Spec => []TypeInvariant
Proof Channel_proof {
    prove setup, routing, TypeInvariant, Handshake;
}
// APChannel.cfg (Apalache) in AsynchronousInterface, FIFO and Composing, one Channel each: INVARIANT TypeInvariant
Proof AsynchronousInterface_APChannel_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
Proof FIFO_APChannel_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
Proof Composing_APChannel_cfg {
    prove setup, routing, TypeInvariant, Handshake;
}
