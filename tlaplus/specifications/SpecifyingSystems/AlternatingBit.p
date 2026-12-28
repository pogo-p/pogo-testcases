// AlternatingBit.tla as P: the alternating bit protocol, a Sender and a Receiver over lossy FIFO queues. The Sender
// holds sBit, sAck and sent, the Receiver rBit and rcvd. msgQ is the eMsg events on their way, ackQ the eAckMsg ones;
// each is numbered by its sender and taken only past the last taken (TLA's Head), so the proof, which delivers in any
// order, keeps TLA's FIFO: one overtaken was lost. Lose is the taker dropping one ($). SndNewValue is the Sender's
// eNew, ReSndMsg its eResend, repeated while it waits. Spec ABC is ABCorrectness.tla's ABCSpec: each step is one of
// its own. P differs: SndAck is the Receiver answering each message it takes, in the same step (TLA may ack at any
// time); the values sent and the entries lost are bounded by constants, any in the proof, so that PTst's runs end.

event eMsg: (nr: int, bit: int, d: int); // a msgQ entry
event eAckMsg: (nr: int, bit: int);      // an ackQ entry
event eNew;                              // the Sender's own steps
event eResend;
event eSnd: (bit: int, d: int);          // told to ABC: SndNewValue, RcvMsg, RcvAck
event eTake: (bit: int, d: int);
event eAckTake: (bit: int);

pure Data(): set[int];
pure bit0(): int;  // Init's sBit, and sAck = rBit = sBit
pure sent0(): int; // Init's sent
pure rcvd0(): int; // Init's rcvd
init-condition (bit0() == 0 || bit0() == 1) && sent0() in Data() && rcvd0() in Data();
pure rounds(): int; // how many values the Sender sends: any number, a few in PTst, so that runs end
pure losses(): int; // how many entries each taker loses: any number, a few in PTst (TLA's SF on taking)
pure sender(): Sender;
pure receiver(): Receiver;
init-condition sender() is Sender && forall (s: Sender) :: s == sender();
init-condition receiver() is Receiver && forall (r: Receiver) :: r == receiver();

machine Sender {
    var sBit: int;
    var sAck: int;
    var sentVal: int; // TLA's sent, a P keyword
    var nr: int;      // eMsgs sent
    var ackNext: int; // the first eAckMsg not taken
    var count: int;   // values sent
    var lost: int;    // eAckMsgs lost
    start state Start {
        entry {
            sBit = bit0();
            sAck = bit0();
            sentVal = sent0();
            nr = 0;
            ackNext = 0;
            count = 0;
            lost = 0;
            send this, eNew;
            goto Ready;
        }
    }
    state Ready { // sAck = sBit
        ignore eResend;
        on eNew do { // SndNewValue
            if (count >= rounds()) {
                return;
            }
            count = count + 1;
            sentVal = choose(Data());
            sBit = 1 - sBit;
            announce eSnd, (bit = sBit, d = sentVal);
            Send();
            send this, eResend;
            goto Waiting;
        }
        on eAckMsg do (m: (nr: int, bit: int)) {
            RcvAck(m.nr, m.bit);
        }
    }
    state Waiting { // sAck # sBit
        on eResend do { // ReSndMsg
            Send();
            send this, eResend;
        }
        on eAckMsg do (m: (nr: int, bit: int)) {
            RcvAck(m.nr, m.bit);
            if (sAck == sBit) {
                send this, eNew;
                goto Ready;
            }
        }
    }
    fun Send() {
        send receiver(), eMsg, (nr = nr, bit = sBit, d = sentVal);
        nr = nr + 1;
    }
    fun RcvAck(n: int, b: int) {
        if (n < ackNext) { // overtaken: lost before
            return;
        }
        if (lost < losses() && $) { // LoseAck
            lost = lost + 1;
            return;
        }
        ackNext = n + 1;
        announce eAckTake, (bit = b,);
        sAck = b;
    }
}

machine Receiver {
    var rBit: int;
    var rcvd: int;
    var next: int; // the first eMsg not taken
    var nr: int;   // eAckMsgs sent
    var lost: int; // eMsgs lost
    start state Start {
        defer eMsg;
        entry {
            rBit = bit0();
            rcvd = rcvd0();
            next = 0;
            nr = 0;
            lost = 0;
            goto Listening;
        }
    }
    state Listening {
        on eMsg do (m: (nr: int, bit: int, d: int)) {
            if (m.nr < next) { // overtaken: lost before
                return;
            }
            if (lost < losses() && $) { // LoseMsg
                lost = lost + 1;
                return;
            }
            next = m.nr + 1;
            announce eTake, (bit = m.bit, d = m.d); // RcvMsg
            rBit = m.bit;
            rcvd = m.d;
            send sender(), eAckMsg, (nr = nr, bit = rBit); // SndAck
            nr = nr + 1;
        }
    }
}
init-condition forall (s: Sender) :: s.sBit == 0 && s.sAck == 0 && s.sentVal == 0 && s.nr == 0 && s.ackNext == 0 &&
    s.count == 0 && s.lost == 0;
init-condition forall (r: Receiver) :: r.rBit == 0 && r.rcvd == 0 && r.next == 0 && r.nr == 0 && r.lost == 0;

// ABCSpec (MCAlternatingBit.cfg's PROPERTY, INSTANCE ABCorrectness): each step of the protocol is an ABCNext step on
// sBit, sAck, rBit, sent, rcvd, or leaves them; ABCInit's values are read at the first step
spec ABC observes eSnd, eTake, eAckTake {
    var known: bool;
    var sBit: int;
    var sAck: int;
    var rBit: int;
    var sentVal: int;
    var rcvd: int;
    start state Watching {
        on eSnd do (m: (bit: int, d: int)) {
            Know();
            assert sAck == sBit && m.bit == 1 - sBit && m.d in Data(), "not CSndNewValue";
            sBit = m.bit;
            sentVal = m.d;
        }
        on eTake do (m: (bit: int, d: int)) {
            Know();
            assert (m.bit == rBit && m.d == rcvd) || (rBit != sBit && m.bit == sBit && m.d == sentVal),
                "not CRcvMsg";
            rBit = m.bit;
            rcvd = m.d;
        }
        on eAckTake do (m: (bit: int)) {
            Know();
            assert m.bit == sAck || (rBit != sAck && m.bit == rBit), "not CRcvAck";
            sAck = m.bit;
        }
    }
    fun Know() {
        if (!known) {
            known = true;
            sBit = bit0();
            sAck = bit0();
            rBit = bit0();
            sentVal = sent0();
            rcvd = rcvd0();
        }
    }
}
init-condition !ABC.known && ABC.sBit == 0 && ABC.sAck == 0 && ABC.rBit == 0 && ABC.sentVal == 0 && ABC.rcvd == 0;

pure bit(b: int): bool = b == 0 || b == 1;
// rBit and rcvd: their start values until the Receiver started
pure rBitIs(b: int): bool = (receiver() is Start && bit0() == b) || (!(receiver() is Start) && receiver().rBit == b);
pure rcvdIs(d: int): bool = (receiver() is Start && rcvd0() == d) || (!(receiver() is Start) && receiver().rcvd == d);
// an eMsg in msgQ (not yet lost or overtaken); one that carries the current value
pure queued(e: eMsg): bool = inflight e && (receiver() is Start || e.nr >= receiver().next);
pure current(e: eMsg): bool = e.bit == sender().sBit && e.d == sender().sentVal;
pure acked(e: eAckMsg): bool = inflight e && e.nr >= sender().ackNext;

Lemma setup {
    invariant consts: bit(bit0()) && sent0() in Data() && rcvd0() in Data();
    invariant one_sender: sender() is Sender && forall (s: Sender) :: s == sender();
    invariant one_receiver: receiver() is Receiver && forall (r: Receiver) :: r == receiver();
}
Lemma routing {
    invariant msg_to: forall (e: eMsg, m: machine) :: sent e && e targets m ==> m == receiver();
    invariant ack_to: forall (e: eAckMsg, m: machine) :: sent e && e targets m ==> m == sender();
    invariant self_to: forall (e: event, m: machine) :: sent e && e targets m && (e is eNew || e is eResend) ==>
        m == sender();
}
// ABTypeInv: msgQ in Seq({0,1} \X Data), ackQ in Seq({0,1}), the bits in {0, 1}, sent and rcvd in Data
Theorem ABTypeInv {
    invariant msgs: forall (e: eMsg) :: sent e ==> bit(e.bit) && e.d in Data();
    invariant acks: forall (e: eAckMsg) :: sent e ==> bit(e.bit);
    invariant sender_vars: bit(sender().sBit) && bit(sender().sAck) &&
        (!(sender() is Start) ==> sender().sentVal in Data());
    invariant receiver_vars: bit(receiver().rBit) && (!(receiver() is Start) ==> receiver().rcvd in Data());
}
// Each queue's entries are numbered, once each, below the count of their sender
Lemma numbering {
    invariant starting: sender() is Start ==> sender().nr == 0 && sender().ackNext == 0 &&
        sender().sBit == 0 && sender().sAck == 0 && rBitIs(bit0()) && rcvdIs(rcvd0()) &&
        (forall (e: eNew) :: !inflight e) && (forall (e: eResend) :: !inflight e) &&
        (forall (e: eMsg) :: !sent e) && (forall (e: eAckMsg) :: !sent e);
    invariant receiver_start: receiver() is Start ==> receiver().nr == 0 && receiver().next == 0 &&
        sender().ackNext == 0 && (forall (e: eAckMsg) :: !sent e);
    invariant counts: sender().nr >= 0 && sender().ackNext >= 0 && receiver().nr >= 0 && receiver().next >= 0;
    invariant msg_nr: forall (e: eMsg, f: eMsg) :: sent e ==> 0 <= e.nr && e.nr < sender().nr &&
        (sent f && e.nr == f.nr ==> e == f);
    invariant ack_nr: forall (e: eAckMsg, f: eAckMsg) :: sent e ==> 0 <= e.nr && e.nr < receiver().nr &&
        (sent f && e.nr == f.nr ==> e == f);
}
// Why the bits work: all equal, then sBit flipped (a new value out), then rBit (taken), then sAck (acked). A queued
// message carries the current value or the one the Receiver last took, the current ones after the others; a queued
// ack carries sAck or rBit, the rBit ones after the others
Lemma bits {
    invariant ready: sender() is Ready ==> sender().sAck == sender().sBit;
    invariant waiting: sender() is Waiting ==> sender().sAck != sender().sBit && sender().nr > 0;
    invariant phases: !(sender() is Start) ==> (sender().sAck == sender().sBit ==> rBitIs(sender().sBit)) &&
        (!rBitIs(sender().sBit) ==> rBitIs(sender().sAck));
    invariant took: !(sender() is Start) && sender().nr > 0 && rBitIs(sender().sBit) ==> rcvdIs(sender().sentVal);
    invariant msg_value: forall (e: eMsg) :: queued(e) ==> current(e) || (rBitIs(e.bit) && rcvdIs(e.d));
    invariant msg_order: forall (e: eMsg, f: eMsg) :: queued(e) && queued(f) && e.nr < f.nr && current(e) ==>
        current(f);
    invariant ack_value: forall (e: eAckMsg) :: acked(e) ==> e.bit == sender().sAck || rBitIs(e.bit);
    invariant ack_order: forall (e: eAckMsg, f: eAckMsg) :: acked(e) && acked(f) && e.nr < f.nr && rBitIs(e.bit) ==>
        rBitIs(f.bit);
}
// ABC's variables are the protocol's
Theorem Refinement {
    invariant before: !ABC.known ==> (sender() is Start || (sender() is Ready && sender().nr == 0 &&
        sender().sBit == bit0() && sender().sAck == bit0() && sender().sentVal == sent0())) &&
        rBitIs(bit0()) && rcvdIs(rcvd0()) && (forall (e: eMsg) :: !sent e) && (forall (e: eAckMsg) :: !sent e);
    invariant mirror: ABC.known ==> !(sender() is Start) && ABC.sBit == sender().sBit &&
        ABC.sAck == sender().sAck && ABC.sentVal == sender().sentVal && rBitIs(ABC.rBit) && rcvdIs(ABC.rcvd);
}

// MCAlternatingBit.cfg: INVARIANT ABTypeInv and PROPERTIES ABCSpec SentLeadsToRcvd, for Data = {d1, d2} and queues
// of 2 at most (CONSTRAINT); here any Data and queues. ABCSpec's safety is spec ABC; ABCFairness and SentLeadsToRcvd
// are PTst's spec Delivered.
Proof MCAlternatingBit_cfg {
    prove setup, routing, ABTypeInv, numbering, bits, Refinement;
}
// AlternatingBit_proof.tla: TypeCorrect, ABSpec => []ABTypeInv
Proof AlternatingBit_proof {
    prove setup, routing, ABTypeInv, numbering, bits, Refinement;
}
