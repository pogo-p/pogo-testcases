// ABCorrectness.tla as P: the alternating bit protocol's correctness spec, a Sender and a Receiver over reliable
// channels. The Sender holds sBit, sAck and sent, the Receiver rBit and rcvd. CRcvMsg reads sBit and sent, CRcvAck
// rBit, so each travels as a message: eMsg carries sBit and sent, eAckMsg rBit. CSndNewValue is the Sender's own step,
// eNew. P differs: the guards rBit # sBit and rBit # sAck are tested on what was told, and the Sender's next step waits
// for the ack it takes (TLA's would be enabled as soon as sAck = sBit, the same state).

event eMsg: (bit: int, d: int); // what CRcvMsg reads: sBit, sent
event eAckMsg: (bit: int);      // what CRcvAck reads: rBit
event eNew;                     // the Sender's own step
event eSent: (d: int);          // told to specs
event eRcvd: (d: int);
event eAcked;

pure Data(): set[int];
init-condition sizeof(Data()) > 0;
pure bit0(): int; // Init's sBit, and sAck = rBit = sBit
init-condition bit0() == 0 || bit0() == 1;
pure sender(): Sender;
pure receiver(): Receiver;
init-condition sender() is Sender && forall (s: Sender) :: s == sender();
init-condition receiver() is Receiver && forall (r: Receiver) :: r == receiver();

machine Sender {
    var sBit: int;
    var sAck: int;
    var sentVal: int; // TLA's sent, a P keyword
    start state Start {
        entry {
            sBit = bit0();
            sAck = bit0();
            sentVal = choose(Data());
            send this, eNew;
            goto Ready;
        }
    }
    state Ready { // sAck = sBit
        on eNew do { // CSndNewValue
            sentVal = choose(Data());
            sBit = 1 - sBit;
            announce eSent, (d = sentVal,);
            send receiver(), eMsg, (bit = sBit, d = sentVal);
            goto Waiting;
        }
    }
    state Waiting {
        on eAckMsg do (m: (bit: int)) { // CRcvAck
            if (m.bit != sAck) {
                sAck = m.bit;
            }
            if (sAck == sBit) {
                announce eAcked;
                send this, eNew;
                goto Ready;
            }
        }
    }
}

machine Receiver {
    var rBit: int;
    var rcvd: int;
    start state Start {
        defer eMsg;
        entry {
            rBit = bit0();
            rcvd = choose(Data());
            goto Listening;
        }
    }
    state Listening {
        on eMsg do (m: (bit: int, d: int)) { // CRcvMsg
            if (m.bit != rBit) {
                rBit = m.bit;
                rcvd = m.d;
                announce eRcvd, (d = rcvd,);
            }
            send sender(), eAckMsg, (bit = rBit,);
        }
    }
}
init-condition forall (s: Sender) :: s.sBit == 0 && s.sAck == 0 && s.sentVal == 0;
init-condition forall (r: Receiver) :: r.rBit == 0 && r.rcvd == 0;

// sBit, sAck, rBit are b: bit0() until their machine started
pure sBitIs(b: int): bool = (sender() is Start && bit0() == b) || (!(sender() is Start) && sender().sBit == b);
pure sAckIs(b: int): bool = (sender() is Start && bit0() == b) || (!(sender() is Start) && sender().sAck == b);
pure rBitIs(b: int): bool = (receiver() is Start && bit0() == b) || (!(receiver() is Start) && receiver().rBit == b);
pure bit(b: int): bool = b == 0 || b == 1;

Lemma setup {
    invariant nonempty: sizeof(Data()) > 0;
    invariant bit_0: bit(bit0());
    invariant one_sender: sender() is Sender && forall (s: Sender) :: s == sender();
    invariant one_receiver: receiver() is Receiver && forall (r: Receiver) :: r == receiver();
}
Lemma routing {
    invariant msg_to: forall (e: eMsg, m: machine) :: sent e && e targets m ==> m == receiver();
    invariant ack_to: forall (e: eAckMsg, m: machine) :: sent e && e targets m ==> m == sender();
    invariant new_to: forall (e: eNew, m: machine) :: sent e && e targets m ==> m == sender();
}
// TypeInv: the bits in {0, 1}, sent and rcvd in Data
Theorem TypeInv {
    invariant bits: bit(sender().sBit) && bit(sender().sAck) && bit(receiver().rBit);
    invariant sent_data: !(sender() is Start) ==> sender().sentVal in Data();
    invariant rcvd_data: !(receiver() is Start) ==> receiver().rcvd in Data();
    invariant msg_type: forall (e: eMsg) :: sent e ==> bit(e.bit) && e.d in Data();
    invariant ack_type: forall (e: eAckMsg) :: sent e ==> bit(e.bit);
}
// The three phases: all bits equal (Ready), sBit flipped (the message on its way), rBit too (the ack on its way); one
// message at a time
Theorem Phases {
    invariant starting: sender() is Start ==> sender().sBit == 0 && sender().sAck == 0 && rBitIs(bit0()) &&
        (forall (e: eNew) :: !inflight e) && (forall (e: eMsg) :: !inflight e) && (forall (e: eAckMsg) :: !inflight e);
    invariant ready: sender() is Ready ==> sAckIs(sender().sBit) && rBitIs(sender().sBit) &&
        (forall (e: eMsg) :: !inflight e) && (forall (e: eAckMsg) :: !inflight e);
    invariant new_ready: forall (e: eNew, f: eNew) :: inflight e ==> sender() is Ready && (inflight f ==> e == f);
    invariant waiting: sender() is Waiting ==> !sAckIs(sender().sBit);
    invariant msg: forall (e: eMsg, f: eMsg) :: inflight e ==> sender() is Waiting && e.bit == sender().sBit &&
        e.d == sender().sentVal &&!rBitIs(sender().sBit) && (inflight f ==> e == f);
    invariant ack: forall (e: eAckMsg, f: eAckMsg) :: inflight e ==> sender() is Waiting &&
        e.bit == sender().sBit && rBitIs(sender().sBit) && (inflight f ==> e == f);
    invariant one: forall (e: eMsg, f: eAckMsg) :: !(inflight e && inflight f);
    invariant receiver_start: receiver() is Start && sender() is Waiting ==> !rBitIs(sender().sBit);
    invariant took: !(receiver() is Start) && rBitIs(sender().sBit) && sender() is Waiting ==>
        receiver().rcvd == sender().sentVal;
}

// ABCorrectness.cfg: INVARIANT TypeInv for Data = {d1, d2}; here any Data. Phases is why: each value sent is taken
// once (Data's, by the message that carries it).
Proof ABCorrectness_cfg {
    prove setup, routing, TypeInv, Phases;
}
