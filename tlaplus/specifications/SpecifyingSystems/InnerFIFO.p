// InnerFIFO.tla (and InnerFIFOInstanced.tla, the same by hand) as P: a Sender, a Buffer and a Receiver joined by two
// handshake channels, Channel.p's, in from the Sender to the Buffer and out from the Buffer to the Receiver. Each wire
// belongs to who drives it: in.val and in.rdy to the Sender, in.ack, q, out.val and out.rdy to the Buffer, out.ack to
// the Receiver. eVal carries a value and the flipped rdy, eAck the flipped ack. SSend is the Sender's eSend, BufRcv the
// Buffer taking an eVal, BufSend its own eForward when out is free and q not empty, RRcv the Receiver taking an eVal.
// P differs: a party learns that ack changed one message after the step (a stutter in between).

event eVal: (val: int, rdy: int); // Send on in or out
event eAck: (ack: int);           // Rcv on in or out
event eSend;                      // the Sender's own step
event eForward;                   // the Buffer's own step
event eSSend: (val: int);         // told to Fifo
event eRRcv: (val: int);

pure Message(): set[int];
init-condition sizeof(Message()) > 0;
pure inRdy0(): int;  // Init's in.rdy, and in.ack = in.rdy
pure outRdy0(): int; // Init's out.rdy, and out.ack = out.rdy
init-condition (inRdy0() == 0 || inRdy0() == 1) && (outRdy0() == 0 || outRdy0() == 1);
pure sender(): Sender;
pure buffer(): Buffer;
pure receiver(): Receiver;
init-condition sender() is Sender && forall (s: Sender) :: s == sender();
init-condition buffer() is Buffer && forall (b: Buffer) :: b == buffer();
init-condition receiver() is Receiver && forall (r: Receiver) :: r == receiver();

machine Sender {
    var val: int;
    var rdy: int;
    start state Start {
        entry {
            val = choose(Message());
            rdy = inRdy0();
            send this, eSend;
            goto Ready;
        }
    }
    state Ready { // SSend
        on eSend do {
            val = choose(Message());
            rdy = 1 - rdy;
            announce eSSend, (val = val,);
            send buffer(), eVal, (val = val, rdy = rdy);
            goto Waiting;
        }
    }
    state Waiting {
        on eAck do (m: (ack: int)) {
            if (m.ack == rdy) {
                send this, eSend;
                goto Ready;
            }
        }
    }
}

machine Buffer {
    var inAck: int;
    var q: seq[int];
    var outVal: int;
    var outRdy: int;
    start state Start {
        defer eVal;
        entry {
            inAck = inRdy0();
            q = default(seq[int]);
            outVal = choose(Message());
            outRdy = outRdy0();
            goto Free;
        }
    }
    state Free { // out.rdy = out.ack
        on eVal do (m: (val: int, rdy: int)) {
            BufRcv(m.val);
            send this, eForward;
        }
        on eForward do { // BufSend
            if (sizeof(q) > 0) {
                outVal = q[0];
                outRdy = 1 - outRdy;
                q -= (0);
                send receiver(), eVal, (val = outVal, rdy = outRdy);
                goto Busy;
            }
        }
    }
    state Busy { // until the Receiver's ack equals out.rdy again
        ignore eForward;
        on eVal do (m: (val: int, rdy: int)) {
            BufRcv(m.val);
        }
        on eAck do (m: (ack: int)) {
            if (m.ack == outRdy) {
                send this, eForward;
                goto Free;
            }
        }
    }
    fun BufRcv(v: int) {
        inAck = 1 - inAck;
        q += (sizeof(q), v);
        send sender(), eAck, (ack = inAck,);
    }
}

machine Receiver {
    var ack: int;
    start state Start {
        defer eVal;
        entry {
            ack = outRdy0();
            goto Listening;
        }
    }
    state Listening { // RRcv
        on eVal do (m: (val: int, rdy: int)) {
            ack = 1 - ack;
            announce eRRcv, (val = m.val,);
            send buffer(), eAck, (ack = ack,);
        }
    }
}

// FIFO.tla, InnerFIFO with q hidden: values of Message come out in the order they went in
spec Fifo observes eSSend, eRRcv {
    var pending: seq[int];
    start state Watching {
        on eSSend do (m: (val: int)) {
            assert m.val in Message(), "a value not in Message sent";
            pending += (sizeof(pending), m.val);
        }
        on eRRcv do (m: (val: int)) {
            assert sizeof(pending) > 0 && pending[0] == m.val, "a value received out of order";
            pending -= (0);
        }
    }
}
init-condition Fifo.pending == default(seq[int]);
init-condition forall (s: Sender) :: s.val == 0 && s.rdy == 0;
init-condition forall (b: Buffer) :: b.inAck == 0 && b.q == default(seq[int]) && b.outVal == 0 && b.outRdy == 0;
init-condition forall (r: Receiver) :: r.ack == 0;

// in.rdy, in.ack, out.rdy, out.ack is v: the start value until the machine that drives it started
pure inRdyIs(v: int): bool = (sender() is Start && inRdy0() == v) || (!(sender() is Start) && sender().rdy == v);
pure inAckIs(v: int): bool = (buffer() is Start && inRdy0() == v) || (!(buffer() is Start) && buffer().inAck == v);
pure outRdyIs(v: int): bool = (buffer() is Start && outRdy0() == v) || (!(buffer() is Start) && buffer().outRdy == v);
pure outAckIs(v: int): bool = (receiver() is Start && outRdy0() == v) ||
    (!(receiver() is Start) && receiver().ack == v);
// k is a place in b's q
pure place(b: Buffer, k: int): bool = 0 <= k && k < sizeof(b.q);
// rdy # ack: a value on its way
pure inFull(): bool = !((inRdyIs(0) && inAckIs(0)) || (inRdyIs(1) && inAckIs(1)));
pure outFull(): bool = !((outRdyIs(0) && outAckIs(0)) || (outRdyIs(1) && outAckIs(1)));

Lemma setup {
    invariant nonempty: sizeof(Message()) > 0;
    invariant bits0: (inRdy0() == 0 || inRdy0() == 1) && (outRdy0() == 0 || outRdy0() == 1);
    invariant one_sender: sender() is Sender && forall (s: Sender) :: s == sender();
    invariant one_buffer: buffer() is Buffer && forall (b: Buffer) :: b == buffer();
    invariant one_receiver: receiver() is Receiver && forall (r: Receiver) :: r == receiver();
}
// in's messages go between the Sender and the Buffer, out's between the Buffer and the Receiver
Lemma routing {
    invariant val_to: forall (e: eVal, m: machine) :: sent e && e targets m ==> m == buffer() || m == receiver();
    invariant ack_to: forall (e: eAck, m: machine) :: sent e && e targets m ==> m == sender() || m == buffer();
    invariant send_to: forall (e: eSend, m: machine) :: sent e && e targets m ==> m == sender();
    invariant forward_to: forall (e: eForward, m: machine) :: sent e && e targets m ==> m == buffer();
}
// TypeInvariant: in and out in [val : Message, rdy : {0, 1}, ack : {0, 1}], q in Seq(Message)
Theorem TypeInvariant {
    invariant in_val: !(sender() is Start) ==> sender().val in Message();
    invariant in_rdy: sender().rdy == 0 || sender().rdy == 1;
    invariant in_ack: buffer().inAck == 0 || buffer().inAck == 1;
    invariant out_val: !(buffer() is Start) ==> buffer().outVal in Message();
    invariant out_rdy: buffer().outRdy == 0 || buffer().outRdy == 1;
    invariant out_ack: receiver().ack == 0 || receiver().ack == 1;
    invariant queue: forall (b: Buffer, k: int) :: place(b, k) ==> b.q[k] in Message();
    invariant val_type: forall (e: eVal) :: sent e ==> e.val in Message() && (e.rdy == 0 || e.rdy == 1);
    invariant ack_type: forall (e: eAck) :: sent e ==> e.ack == 0 || e.ack == 1;
}
// Each channel's handshake, as Channel.p's: rdy # ack exactly while its value is on its way, one message at a time
Lemma handshakes {
    invariant starting: sender() is Start ==> sender().rdy == 0 && inAckIs(inRdy0()) &&
        (forall (e: eSend) :: !inflight e) && (forall (e: eVal) :: !(inflight e && e targets buffer())) &&
        (forall (e: eAck) :: !(inflight e && e targets sender()));
    invariant ready: sender() is Ready ==> !inFull() && (forall (e: eVal) :: !(inflight e && e targets buffer())) &&
        (forall (e: eAck) :: !(inflight e && e targets sender()));
    invariant send_ready: forall (e: eSend, f: eSend) :: inflight e ==> sender() is Ready && (inflight f ==> e == f);
    invariant in_val: forall (e: eVal, f: eVal) :: inflight e && e targets buffer() ==> sender() is Waiting &&
        e.val == sender().val && e.rdy == sender().rdy && inFull() && (inflight f && f targets buffer() ==> e == f);
    invariant in_ack: forall (e: eAck, f: eAck) :: inflight e && e targets sender() ==> sender() is Waiting &&
        e.ack == sender().rdy && !inFull() && (inflight f && f targets sender() ==> e == f);
    invariant in_one: forall (e: eVal, f: eAck) :: !(inflight e && e targets buffer() && inflight f &&
        f targets sender());
    invariant in_full: inFull() ==> sender() is Waiting;
    invariant buffer_start: buffer() is Start ==> !outFull() && sizeof(buffer().q) == 0 &&
        (forall (e: eForward) :: !inflight e) && (forall (e: eVal) :: !(inflight e && e targets receiver())) &&
        (forall (e: eAck) :: !(inflight e && e targets buffer()));
    invariant free: buffer() is Free ==> !outFull() && (forall (e: eVal) :: !(inflight e && e targets receiver())) &&
        (forall (e: eAck) :: !(inflight e && e targets buffer()));
    invariant out_val: forall (e: eVal, f: eVal) :: inflight e && e targets receiver() ==> buffer() is Busy &&
        e.val == buffer().outVal && e.rdy == buffer().outRdy && outFull() &&
        (inflight f && f targets receiver() ==> e == f);
    invariant out_ack: forall (e: eAck, f: eAck) :: inflight e && e targets buffer() ==> buffer() is Busy &&
        e.ack == buffer().outRdy && !outFull() && (inflight f && f targets buffer() ==> e == f);
    invariant out_one: forall (e: eVal, f: eAck) :: !(inflight e && e targets receiver() && inflight f &&
        f targets buffer());
    invariant out_full: outFull() ==> buffer() is Busy;
}
// What Fifo has seen sent and not received: out's value if on its way, then q, then in's value if on its way
Lemma queue {
    invariant lengths: forall (b: Buffer) :: (inFull() && outFull() ==> sizeof(Fifo.pending) == sizeof(b.q) + 2) &&
        (inFull() && !outFull() ==> sizeof(Fifo.pending) == sizeof(b.q) + 1) &&
        (!inFull() && outFull() ==> sizeof(Fifo.pending) == sizeof(b.q) + 1) &&
        (!inFull() && !outFull() ==> sizeof(Fifo.pending) == sizeof(b.q));
    invariant in_last: forall (s: Sender) :: inFull() ==> Fifo.pending[sizeof(Fifo.pending) - 1] == s.val;
    invariant out_first: forall (b: Buffer) :: outFull() ==> Fifo.pending[0] == b.outVal;
    invariant in_queue: forall (b: Buffer, k: int) :: place(b, k) ==>
        (outFull() ==> b.q[k] == Fifo.pending[k + 1]) && (!outFull() ==> b.q[k] == Fifo.pending[k]);
}

// MCInnerFIFO.cfg: INVARIANT TypeInvariant for Message = {m1, m2, m3} and q no longer than qLen = 3 (CONSTRAINT); here
// any Message and q of any length. Fifo's asserts, FIFO.tla's order, hold with it.
Proof MCInnerFIFO_cfg {
    prove setup, routing, TypeInvariant, handshakes, queue;
}
// APInnerFIFO.cfg (Apalache): INVARIANT ChannelTypeInvariants, TypeInvariant without q's type, for two messages
Proof APInnerFIFO_cfg {
    prove setup, routing, TypeInvariant, handshakes, queue;
}
// APInnerFIFOInstanced.cfg (Apalache): the same of InnerFIFOInstanced
Proof APInnerFIFOInstanced_cfg {
    prove setup, routing, TypeInvariant, handshakes, queue;
}
// APMCInnerFIFO.cfg (Apalache): ChannelTypeInvariants for three messages, and Len(q) <= qLen = 3, which is no invariant
// of Spec (SSend and BufRcv grow q without bound), only of Apalache's bounded runs: left out
Proof APMCInnerFIFO_cfg {
    prove setup, routing, TypeInvariant, handshakes, queue;
}
// InnerFIFO_proof.tla: TypeCorrect, Spec => []TypeInvariant
Proof InnerFIFO_proof {
    prove setup, routing, TypeInvariant, handshakes, queue;
}
