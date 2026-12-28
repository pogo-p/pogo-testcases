// tcp.tla as P: RFC 9293's connection state machine between two Peer machines, TLA's connstate[p] the P state and
// tcb[p] its variable. network[p], the segments on their way to p, are eSeg events numbered by their sender: p takes
// the one numbered next (TLA's IsPrefix) when its state handles that kind, else sends it back to itself, as TLA's head
// waits. User commands are eCmd; a peer's own eTick is its user's next command or Note3's RST from a state with a TCB.
// eTimer is a timer a state starts: TIME-WAIT's 2MSL, and a user giving up on SYN-SENT (Spec's WF on CLOSE_SYN_SENT).
// P differs: network[p] = <<>> is p.next == q.out, every segment q sent taken (lemma full). Note2, FIN-WAIT-1 taking
// <<FIN, ACKofFIN>> at once, is FinWait1's FIN then Closing's ACKofFIN, the same two segments and end state.

enum Kind { SYN, SYN_ACK, ACK, RST, FIN, ACK_OF_FIN }
enum Cmd { ACTIVE_OPEN, PASSIVE_OPEN, SEND, CLOSE }
enum Conn { CLOSED, LISTEN, SYN_SENT, SYN_RECEIVED, ESTABLISHED, FIN_WAIT_1, FIN_WAIT_2, CLOSING, CLOSE_WAIT, LAST_ACK,
    TIME_WAIT }

event eSeg: (kind: Kind, nr: int);
event eCmd: (cmd: Cmd);
event eTick;
event eTimer;
event eConn: (p: machine, st: Conn, out: int, next: int); // a peer's step, for PTst

pure peerA(): machine;
pure peerB(): machine;
pure other(p: machine): machine; // the remote peer
pure ticks(): int;  // how many eTicks a peer takes: any number, a few in PTst
pure opens(): bool; // whether a user opens again (MCtcp.cfg's SingleActiveOpen: no)
init-condition peerA() is Peer && peerB() is Peer && peerA() != peerB();
init-condition forall (p: Peer) :: p == peerA() || p == peerB();
init-condition other(peerA()) == peerB() && other(peerB()) == peerA();
init-condition forall (p: Peer) :: !p.tcb && p.out == 0 && p.next == 0;

machine Peer {
    var tcb: bool;
    var out: int;   // segments sent to the other peer
    var last: Kind; // the last of them
    var next: int;  // segments taken from the other peer
    var steps: int; // eTicks taken

    start state Start {
        entry {
            send this, eTick;
            goto Closed;
        }
    }
    state Closed {
        ignore eTimer;
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == ACTIVE_OPEN) { // ACTIVE_OPEN
                tcb = true;
                Send(SYN, SYN_SENT);
                goto SynSent;
            } else if (c.cmd == PASSIVE_OPEN) { // PASSIVE_OPEN
                tcb = true;
                Show(LISTEN);
                goto Listen;
            }
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != RST) {
                send this, eSeg, m;
            } else if ($) { // Note3, receive RST
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state Listen {
        ignore eTimer;
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == SEND) { // SEND
                Send(SYN, SYN_SENT);
                goto SynSent;
            } else if (c.cmd == CLOSE) { // CLOSE_LISTEN
                tcb = false;
                Show(CLOSED);
                goto Closed;
            }
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != SYN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == SYN) { // Listen
                Reply(SYN_ACK, SYN_RECEIVED);
                goto SynReceived;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state SynSent {
        entry {
            send this, eTimer;
        }
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == CLOSE) { // CLOSE_SYN_SENT
                tcb = false;
                Show(CLOSED);
                goto Closed;
            }
        }
        on eTimer do {
            if ($$) { // CLOSE_SYN_SENT, the user giving up: fair, Spec's WF on it
                tcb = false;
                Show(CLOSED);
                goto Closed;
            }
            send this, eTimer;
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != SYN && m.kind != SYN_ACK && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == SYN) { // SynSent, simultaneous open
                Reply(SYN_ACK, SYN_RECEIVED);
                goto SynReceived;
            } else if (m.kind == SYN_ACK) { // SynSent
                Reply(ACK, ESTABLISHED);
                goto Established;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state SynReceived {
        ignore eTimer;
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == CLOSE) { // CLOSE_SYN_RECEIVED
                Send(FIN, FIN_WAIT_1);
                goto FinWait1;
            }
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != ACK && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == ACK) { // SynReceived, ACK of SYN
                Recv(ESTABLISHED);
                goto Established;
            } else if ($) { // SynReceived's RST, and Note3
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state Established {
        ignore eTimer;
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == CLOSE) { // CLOSE_ESTABLISHED
                Send(FIN, FIN_WAIT_1);
                goto FinWait1;
            }
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != FIN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == FIN) { // Established
                Reply(ACK_OF_FIN, CLOSE_WAIT);
                goto CloseWait;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state FinWait1 {
        ignore eCmd, eTimer;
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != FIN && m.kind != ACK_OF_FIN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == FIN) { // FinWait1, and Note2's first half
                Reply(ACK_OF_FIN, CLOSING);
                goto Closing;
            } else if (m.kind == ACK_OF_FIN) { // FinWait1
                Recv(FIN_WAIT_2);
                goto FinWait2;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state FinWait2 {
        ignore eCmd, eTimer;
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != FIN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == FIN) { // FinWait2
                Reply(ACK_OF_FIN, TIME_WAIT);
                goto TimeWait;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state Closing {
        ignore eCmd, eTimer;
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != ACK_OF_FIN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == ACK_OF_FIN) { // Closing, and Note2's second half
                Recv(TIME_WAIT);
                goto TimeWait;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state CloseWait {
        ignore eTimer;
        on eCmd do (c: (cmd: Cmd)) {
            if (c.cmd == CLOSE) { // CLOSE_CLOSE_WAIT
                Send(FIN, LAST_ACK);
                goto LastAck;
            }
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != RST) {
                send this, eSeg, m;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state LastAck {
        ignore eCmd, eTimer;
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != ACK_OF_FIN && m.kind != RST) {
                send this, eSeg, m;
            } else if (m.kind == ACK_OF_FIN) { // LastAck
                Recv(CLOSED);
                goto Closed;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }
    state TimeWait {
        entry {
            if (tcb) {
                send this, eTimer;
            }
        }
        ignore eCmd;
        on eTimer do {
            if ($$) { // TimeWait, the 2MSL timeout: fair, WF_vars(System)
                tcb = false;
                Show(CLOSED);
                goto Closed;
            }
            send this, eTimer;
        }
        on eSeg do (m: (kind: Kind, nr: int)) {
            if (m.nr != next || m.kind != RST) {
                send this, eSeg, m;
            } else if ($) {
                Recv(LISTEN);
                goto Listen;
            } else {
                Recv(CLOSED);
                goto Closed;
            }
        }
        on eTick do {
            if (Tick()) {
                goto TimeWait;
            }
        }
    }

    // Take the next segment, going to st
    fun Recv(st: Conn) {
        next = next + 1;
        Show(st);
    }
    // Take the next segment and answer it, going to st
    fun Reply(kind: Kind, st: Conn) {
        next = next + 1;
        Send(kind, st);
    }
    fun Send(kind: Kind, st: Conn) {
        out = out + 1;
        last = kind;
        Show(st);
        send other(this), eSeg, (kind = kind, nr = out - 1);
    }
    // The user's next command, or Note3's RST: a state with a TCB may send one, going to TIME-WAIT
    fun Tick(): bool {
        steps = steps + 1;
        if (steps < ticks()) {
            send this, eTick;
        }
        if ($) {
            if (!opens() || $) {
                send this, eCmd, (cmd = CLOSE,);
            } else if ($) {
                send this, eCmd, (cmd = ACTIVE_OPEN,);
            } else if ($) {
                send this, eCmd, (cmd = PASSIVE_OPEN,);
            } else {
                send this, eCmd, (cmd = SEND,);
            }
        } else if (tcb && $) {
            Send(RST, TIME_WAIT);
            return true;
        }
        return false;
    }
    fun Show(st: Conn) {
        announce eConn, (p = this, st = st, out = out, next = next);
    }
}

// network[p] = <<>>: p has taken every segment q sent
pure empty(p: Peer, q: Peer): bool = p.next == q.out;
pure postEst(p: Peer): bool = !(p is Listen || p is SynSent || p is SynReceived);

// Setup: two peers, each the other's remote
Lemma setup {
    invariant peers: peerA() is Peer && peerB() is Peer && peerA() != peerB();
    invariant only_two: forall (p: Peer) :: p == peerA() || p == peerB();
    invariant remote: other(peerA()) == peerB() && other(peerB()) == peerA();
}

// Chan: the segments on their way to p are those q sent and p hasn't taken, the last of them q's last
Lemma chan {
    invariant seg_to: forall (e: eSeg) :: inflight e ==> e targets peerA() || e targets peerB();
    invariant seg_range: forall (p: Peer, q: Peer, e: eSeg) :: p != q && inflight e && e targets p ==>
        p.next <= e.nr && e.nr < q.out;
    invariant seg_last: forall (p: Peer, q: Peer, e: eSeg) :: p != q && inflight e && e targets p &&
        e.nr == q.out - 1 ==> e.kind == q.last;
    invariant seg_one: forall (e1: eSeg, e2: eSeg, p: Peer) :: inflight e1 && inflight e2 && e1 targets p &&
        e2 targets p && e1.nr == e2.nr ==> e1 == e2;
    invariant taken: forall (p: Peer, q: Peer) :: p != q ==> 0 <= p.next && p.next <= q.out;
}
// Full: each segment between them is on its way
Lemma full {
    invariant full: forall (p: Peer, q: Peer, i: int) :: p != q && p.next <= i && i < q.out ==>
        exists (e: eSeg) :: inflight e && e targets p && e.nr == i;
}

// tcp_proof.tla's IndInv: TypeOK is P's typing; the Aux clauses as Apalache found them, network[p] = <<X>> being one
// segment left whose kind is q's last, and Aux_EST_evidence's HasMsg over every kind a queue not empty
Lemma ind {
    invariant singleton_rst: forall (p: Peer, q: Peer) :: p != q && p.next + 1 == q.out && q.last == RST &&
        empty(q, p) ==> !(q is Established);
    invariant singleton_ack: forall (p: Peer, q: Peer) :: p != q && p.next + 1 == q.out && q.last == ACK &&
        empty(q, p) && p is SynReceived ==> q is Established;
    invariant singleton_ackoffin: forall (p: Peer, q: Peer) :: p != q && p.next + 1 == q.out &&
        q.last == ACK_OF_FIN && empty(q, p) && (p is FinWait1 || p is Closing || p is LastAck) ==>
        !(q is Established);
    invariant est_evidence: forall (p: Peer, q: Peer) :: p != q && p is Established ==>
        postEst(q) || !empty(p, q) || !empty(q, p);
    invariant last_msg: forall (p: Peer, q: Peer) :: p != q && !empty(p, q) ==>
        (q is SynReceived ==> q.last == SYN_ACK) && (q is FinWait1 ==> q.last == FIN || q.last == RST) &&
        (q is CloseWait ==> q.last == ACK_OF_FIN) && (q is LastAck ==> q.last == FIN) &&
        (q is Closing ==> q.last == ACK_OF_FIN) && (q is SynSent ==> q.last == SYN);
    invariant rst_at_end: forall (p: Peer, q: Peer) :: p != q && !empty(p, q) && q.last == RST ==>
        q is TimeWait || q is Closed || q is Listen;
    invariant inv_counted: forall (p: Peer, q: Peer) :: p != q && empty(p, q) && empty(q, p) ==>
        (p is Established) == (q is Established);
}

// Inv: with no segment on its way to either peer, one is ESTABLISHED just when the other is
Theorem Inv {
    invariant inv: forall (p: Peer, q: Peer) :: p != q && (forall (e: eSeg) :: inflight e ==> !(e targets p)) &&
        (forall (e: eSeg) :: inflight e ==> !(e targets q)) ==> (p is Established) == (q is Established);
}

// APtcp.cfg: INVARIANT Inv, two peers, from Init
Proof APtcp_cfg {
    prove setup, chan, full, ind, Inv;
}
// tcp_proof.tla: IndInvInit, IndInvIsInductive, SpecImpliesInv; TypeCorrect is P's typing
Proof tcp_proof {
    prove setup, chan, full, ind, Inv;
}
// MCtcp.cfg: INVARIANTS TypeOK and Inv from MCInit, a state Init reaches; PROPERTY Prop is PTst's spec Opened
Proof MCtcp_cfg {
    prove setup, chan, full, ind, Inv;
}
// IndInv_apa.tla: no model of its own (IndInv_apa.cfg and IndInv_apa_init.cfg are Apalache's); its IndInv is ind's
