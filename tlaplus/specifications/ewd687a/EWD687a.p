// EWD687a.tla (Dijkstra-Scholten) as P: a Proc machine per process, messages eMsg along the edges of a graph and
// their eAck back. A process counts, per out-neighbour, the messages it sent and has no ack for (sentUnacked) and,
// per in-neighbour, those it received and hasn't acked (rcvdUnacked); upEdge is parent, the in-neighbour whose message
// found it neutral. It steps by events it sends itself: eAct while active (send a message to an out-neighbour, or
// go idle) and eAckStep while it may ack (any received message but the last one from its parent, which waits until
// it is passive with nothing else outstanding); it forgets its parent once neutral. The leader starts active and has
// no in-edges. Processes announce their counters and parent for PTst.

event eAct;
event eAckStep;
event eMsg: (p: Proc, q: Proc, sentUnacked: int); // along edge <<p, q>>, with p's sentUnacked[q] after it
event eAck: (p: Proc, q: Proc, rcvdUnacked: int); // back along <<p, q>>, with q's rcvdUnacked[p] after it
event eGotMsg: (p: Proc, q: Proc, rcvdUnacked: int);
event eGotAck: (p: Proc, q: Proc, sentUnacked: int);
event eState: (n: Proc, active: bool, neutral: bool, parent: Proc);

// The graph: outs(p) and ins(p) are p's out- and in-neighbours; the leader has none of the latter
pure leader(): Proc;
pure outs(p: Proc): set[Proc];
pure ins(p: Proc): set[Proc];
init-condition leader() is Proc && sizeof(ins(leader())) == 0;
init-condition forall (p: Proc, q: Proc) :: (q in outs(p)) == (p in ins(q)) && !(p in outs(p));
init-condition forall (p: Proc) :: !(default(Proc) in outs(p)) && !(default(Proc) in ins(p));

machine Proc {
    var active: bool;
    var sentUnacked: map[Proc, int]; // by out-neighbour
    var rcvdUnacked: map[Proc, int]; // by in-neighbour
    var totalSent: int;       // the sums of the two, which neutral needs
    var totalRcvd: int;
    var parent: Proc;         // upEdge's tail, or null for NotAnEdge
    var acting: bool;         // an eAct is on its way
    var acking: bool;         // an eAckStep is on its way

    start state Start {
        entry {
            active = this == leader();
            sentUnacked = default(map[Proc, int]);
            rcvdUnacked = default(map[Proc, int]);
            totalSent = 0;
            totalRcvd = 0;
            parent = default(Proc);
            acting = false;
            acking = false;
            Tell();
            Wake();
            goto Running;
        }
    }
    state Running {
        on eAct do { // SendMsg or Idle
            var q: Proc;
            acting = false;
            if ($ && sizeof(outs(this)) > 0) {
                q = choose(outs(this));
                sentUnacked[q] = Count(sentUnacked, q) + 1;
                totalSent = totalSent + 1;
                send q, eMsg, (p = this, q = q, sentUnacked = sentUnacked[q]);
            } else {
                active = false;
                Tell();
            }
            Wake();
        }
        on eAckStep do { // SendAck, on an in-edge picked at random; a pick that may not ack is retried
            var e: Proc;
            acking = false;
            if (sizeof(ins(this)) == 0) {
                return;
            }
            e = choose(ins(this), ins(this)); // fair: WF_vars(Next) never retries the wrong edge forever
            if (MayAck(e)) {
                rcvdUnacked[e] = Count(rcvdUnacked, e) - 1;
                totalRcvd = totalRcvd - 1;
                if (Neutral()) {
                    parent = default(Proc);
                }
                Tell(); // before the ack, which another process may act on at once
                send e, eAck, (p = e, q = this, rcvdUnacked = rcvdUnacked[e]);
            }
            Wake();
        }
        on eMsg do (m: (p: Proc, q: Proc, sentUnacked: int)) { // RcvMsg
            if (Neutral()) {
                parent = m.p;
            }
            rcvdUnacked[m.p] = Count(rcvdUnacked, m.p) + 1;
            totalRcvd = totalRcvd + 1;
            active = true;
            Tell();
            announce eGotMsg, (p = m.p, q = this, rcvdUnacked = rcvdUnacked[m.p]);
            Wake();
        }
        on eAck do (m: (p: Proc, q: Proc, rcvdUnacked: int)) { // RcvAck
            sentUnacked[m.q] = Count(sentUnacked, m.q) - 1;
            totalSent = totalSent - 1;
            announce eGotAck, (p = this, q = m.q, sentUnacked = sentUnacked[m.q]);
            Tell();
            Wake();
        }
    }

    // SendAck's guard: a message from p to ack, and not the last one from the parent while p isn't otherwise neutral
    fun MayAck(p: Proc): bool {
        var r: int;
        r = Count(rcvdUnacked, p);
        return r > 0 && (p != parent || r > 1 || (!active && totalRcvd == r && totalSent == 0));
    }
    // a counter, 0 until its edge is first used
    fun Count(c: map[Proc, int], p: Proc): int {
        if (p in c) {
            return c[p];
        }
        return 0;
    }
    fun Neutral(): bool {
        return !active && totalRcvd == 0 && totalSent == 0;
    }
    // some in-edge passes MayAck: any, unless the one message left is the parent's and p isn't otherwise neutral
    fun CanAck(): bool {
        if (totalRcvd == 0) {
            return false;
        }
        if (Count(rcvdUnacked, parent) == 1 && totalRcvd == 1) {
            return !active && totalSent == 0;
        }
        return true;
    }
    fun Tell() {
        announce eState, (n = this, active = active, neutral = Neutral(), parent = parent);
    }
    fun Wake() {
        if (!acting && active) {
            acting = true;
            send this, eAct;
        }
        if (!acking && CanAck()) {
            acking = true;
            send this, eAckStep;
        }
    }
}

Lemma graph {
    invariant leader_proc: leader() is Proc && sizeof(ins(leader())) == 0;
    invariant edges: forall (p: Proc, q: Proc) :: (q in outs(p)) == (p in ins(q)) && !(p in outs(p));
    invariant no_null: forall (p: Proc) :: !(default(Proc) in outs(p)) && !(default(Proc) in ins(p));
}
Lemma routing {
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant ackstep_to: forall (e: eAckStep, m: machine) :: sent e && e targets m ==> m is Proc;
}
// TypeOK, of what a first-order proof can state: messages and acks go along edges, and upEdge is an in-edge or none
Theorem TypeOK {
    invariant msg_to: forall (e: eMsg, m: machine) :: sent e && e targets m ==> m is Proc && m == e.q &&
        e.p is Proc && e.q in outs(e.p);
    invariant ack_to: forall (e: eAck, m: machine) :: sent e && e targets m ==> m is Proc && m == e.p &&
        e.q is Proc && e.q in outs(e.p);
    invariant up_edge: forall (n: Proc) :: !(n is Start) && n.parent != default(Proc) ==> n.parent in ins(n);
}

// MCEWD687a.cfg: INVARIANTS TypeOK, CountersConsistent, TreeWithRoot and DT1Inv, for a leader and three processes.
// TypeOK is proved here, but for the counters being naturals. Not proved: CountersConsistent counts the messages
// and acks in flight on an edge, TreeWithRoot says the upEdges form a tree (no cycle), and DT1Inv rests on both;
// none is first-order. PTst's specs check them all, with DT2.
Proof MCEWD687a_cfg {
    prove graph;
    prove routing using graph;
    prove TypeOK using graph, routing;
}
// EWD687a_proof.tla: CountersConsistent, TreeWithRoot and DT1Inv, as above
Proof EWD687a_proof {
    prove graph;
    prove routing using graph;
    prove TypeOK using graph, routing;
}
// EWD687a_anim.cfg: not translated: InterestingBehavior fails once a run has been interesting enough, to end TLC's
// trace for an animation
