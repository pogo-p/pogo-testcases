// EWD840.tla as P: a Node machine per node of a ring and the token an eToken message, which goes from a node to
// pred(node), N-1 down to 0 (leader()). TLA's SendMsg wakes its receiver in the same step, which EWD840 relies on,
// so a message is a rendezvous: the sender stays active until the receiver's eAck, sent once it is active. A node
// steps by events it sends itself: eAct while active (Environment: send work, blackened when to a node of higher
// number, or turn passive) and ePass while it can pass the token (System: if passive, black, or the token black;
// blackened if the node is black), turning white. Node 0 starts a probe after an inconclusive round, or announces
// eDetected after a conclusive one. A node waiting for an eAck keeps a token that reaches it till the eAck is in.

event eAct;
event ePass;
event eWork: (from: Node);
event eAck: (n: Node); // the receiver, now active
event eToken: (black: bool);
event eAwake: (n: Node, active: bool); // a node's start, for PTst
event eIdle: (n: Node);                // Deactivate, for PTst
event eDetected;

// The ring: rank(n) is TLA's n, leader() is node 0 and the token goes to pred(n), rank(n) - 1, or from 0 to N-1
pure leader(): Node;
pure pred(n: Node): Node;
pure rank(n: Node): int;
pure nodes(): set[Node]; // Node
pure tokenAt(): Node;    // where the token starts
init-condition leader() is Node && rank(leader()) == 0 && tokenAt() is Node && !(default(Node) in nodes());
init-condition forall (n: Node) :: n in nodes() && pred(n) is Node && rank(n) >= 0;
init-condition forall (n: Node) :: n != leader() ==> rank(pred(n)) == rank(n) - 1;
init-condition forall (n: Node) :: rank(n) <= rank(pred(leader()));
init-condition forall (n: Node, m: Node) :: rank(n) == rank(m) ==> n == m;

machine Node {
    var active: bool;
    var black: bool;    // color
    var holding: bool;  // tpos = self
    var tblack: bool;   // tcolor, while held
    var acting: bool;   // an eAct is on its way
    var passing: bool;  // an ePass is on its way
    var detected: bool;

    start state Start {
        entry {
            active = $;
            black = $;
            holding = this == tokenAt();
            tblack = true;
            acting = false;
            passing = false;
            detected = false;
            announce eAwake, (n = this, active = active);
            Wake();
            goto Running;
        }
    }
    state Running {
        on eAct do {
            acting = false;
            if ($ && SendMsg()) {
                goto Sending;
            }
            active = false;
            announce eIdle, (n = this,);
            Wake();
        }
        on ePass do {
            passing = false;
            if (holding && CanPass()) { // a message may have woken it since
                Pass();
            }
            Wake();
        }
        on eWork do (m: (from: Node)) {
            Woken(m.from);
            Wake();
        }
        on eToken do (t: (black: bool)) {
            Take(t.black);
            Wake();
        }
    }
    state Sending { // waits for the receiver to be active
        defer ePass;
        on eAck do {
            Wake();
            goto Running;
        }
        on eWork do (m: (from: Node)) {
            Woken(m.from);
        }
        on eToken do (t: (black: bool)) {
            Take(t.black);
        }
    }

    fun Woken(from: Node) {
        active = true;
        send from, eAck, (n = this,);
    }
    fun Take(b: bool) {
        holding = true;
        tblack = b;
    }
    // InitiateProbe at node 0 after an inconclusive round; PassToken elsewhere
    fun CanPass(): bool {
        if (this == leader()) {
            return tblack || black;
        }
        return !active || black || tblack;
    }
    fun Pass() {
        if (this == leader()) {
            send pred(this), eToken, (black = false,);
        } else {
            send pred(this), eToken, (black = tblack || black,);
        }
        black = false;
        holding = false;
    }
    // SendMsg to any other node, if there is one
    fun SendMsg(): bool {
        var others: set[Node];
        var j: Node;
        others = nodes();
        others -= (this);
        if (sizeof(others) == 0) {
            return false;
        }
        j = choose(others);
        if (rank(j) > rank(this)) {
            black = true;
        }
        send j, eWork, (from = this,);
        return true;
    }
    // step again while there is something to do; node 0 checks for termination
    fun Wake() {
        if (holding && this == leader() && !detected && !active && !black && !tblack) {
            detected = true;
            announce eDetected;
        }
        if (!acting && active) {
            acting = true;
            send this, eAct;
        }
        if (!passing && holding && CanPass()) {
            passing = true;
            send this, ePass;
        }
    }
}

// busy(n): n is active, or about to be, by a message on its way or its start
pure busy(n: Node): bool = n is Start || n.active || exists (e: eWork) :: inflight e && e targets n;
// the token is at t (tpos = t): t holds it, it is on its way to t, or t starts with it
pure at(t: Node): bool = (t is Start && t == tokenAt()) || (!(t is Start) && t.holding) ||
    exists (e: eToken) :: inflight e && e targets t;
// tcolor = "black", with the token at t
pure tokenBlack(t: Node): bool = (t is Start && t == tokenAt()) || (!(t is Start) && t.holding && t.tblack) ||
    exists (e: eToken) :: inflight e && e targets t && e.black;
// color[j] = "black", of a node that has started
pure isBlack(j: Node): bool = !(j is Start) && j.black;

// The ring, as the init conditions say
Lemma ring {
    invariant leader_node: leader() is Node && rank(leader()) == 0 && tokenAt() is Node &&
        !(default(Node) in nodes());
    invariant preds: forall (n: Node) :: n in nodes() && pred(n) is Node && rank(n) >= 0;
    invariant down: forall (n: Node) :: n != leader() ==> rank(pred(n)) == rank(n) - 1;
    invariant top: forall (n: Node) :: rank(n) <= rank(pred(leader()));
    invariant unique: forall (n: Node, m: Node) :: rank(n) == rank(m) ==> n == m;
}
// TypeOK: one token; a node's own steps, and a sender waiting for its one message's eAck, active and blackened if
// it sent to a node of higher number
Lemma TypeOK {
    invariant act_to: forall (e: eAct, n: machine) :: inflight e && e targets n ==> n is Node;
    invariant act_running: forall (e: eAct, n: Node) :: inflight e && e targets n ==> n is Running && n.acting &&
        n.active;
    invariant one_act: forall (e: eAct, f: eAct, n: machine) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant pass_to: forall (e: ePass, n: machine) :: inflight e && e targets n ==> n is Node;
    invariant pass_started: forall (e: ePass, n: Node) :: inflight e && e targets n ==> !(n is Start) && n.passing;
    invariant one_pass: forall (e: ePass, f: ePass, n: machine) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant token_to: forall (e: eToken, n: machine) :: sent e && e targets n ==> n is Node;
    invariant held_once: forall (n: Node, m: Node) :: !(n is Start) && !(m is Start) && n.holding && m.holding ==>
        n == m;
    invariant held_or_moving: forall (n: Node, e: eToken) :: !(n is Start) && n.holding ==> !inflight e;
    invariant one_moving: forall (e: eToken, f: eToken) :: inflight e && inflight f ==> e == f;
    invariant start_held: forall (n: Node, e: eToken) :: n is Start && n == tokenAt() ==> !inflight e &&
        forall (m: Node) :: !(m is Start) ==> !m.holding;
    invariant somewhere: exists (t: Node) :: at(t);
    invariant work_from: forall (e: eWork, s: Node, n: Node) :: inflight e && e.from == s && e targets n ==>
        s is Sending && s.active && s != n && (rank(n) > rank(s) ==> s.black);
    invariant work_one: forall (e: eWork, f: eWork) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant work_sender: forall (e: eWork) :: inflight e ==> e.from is Node && e.from is Sending;
    invariant ack_to: forall (e: eAck, s: machine) :: inflight e && e targets s ==> s is Sending;
    invariant ack_one: forall (e: eAck, f: eAck, s: machine) :: inflight e && inflight f && e targets s &&
        f targets s ==> e == f;
    invariant sending: forall (s: Node) :: s is Sending ==> s.active && !s.acting &&
        ((exists (e: eWork) :: inflight e && e.from == s) || (exists (e: eAck) :: inflight e && e targets s)) &&
        !((exists (e: eWork) :: inflight e && e.from == s) && (exists (e: eAck) :: inflight e && e targets s));
}
// Inv: with the token at t, every node of higher number is passive (P0), or one of lower or equal number is black
// (P1), or the token is (P2)
Theorem Inv {
    invariant inv: forall (t: Node) :: at(t) ==> (forall (i: Node) :: rank(i) > rank(t) ==> !busy(i)) ||
        (exists (j: Node) :: rank(j) <= rank(t) && isBlack(j)) || tokenBlack(t);
    // a white token has passed every node of higher number, so they have started
    invariant started_above: forall (t: Node, i: Node) :: at(t) && !tokenBlack(t) && rank(i) > rank(t) ==>
        !(i is Start);
}
// TerminationDetection: node 0 detects only once all nodes are passive, and they stay so
Theorem TerminationDetection {
    invariant detected: forall (n: Node) :: !(n is Start) && n.detected ==> n == leader() &&
        forall (i: Node) :: !busy(i);
}

// EWD840.cfg: INVARIANTS TypeOK, TerminationDetection and Inv, for N = 3; here any ring. PROPERTIES Liveness and
// TDSpec (SyncTerminationDetection's TDCorrect and Liveness) are PTst's spec.
Proof EWD840_cfg {
    prove ring, TypeOK;
    prove Inv using ring, TypeOK;
    prove TerminationDetection using ring, TypeOK, Inv;
}
// APEWD840.cfg: TypeOK and TerminationDetection, for Apalache
Proof APEWD840_cfg {
    prove ring, TypeOK;
    prove Inv using ring, TypeOK;
    prove TerminationDetection using ring, TypeOK, Inv;
}
// EWD840_proof.tla: Invariant and Safety, as above; Live and the refinement of SyncTerminationDetection are PTst's
Proof EWD840_proof {
    prove ring, TypeOK;
    prove Inv using ring, TypeOK;
    prove TerminationDetection using ring, TypeOK, Inv;
}

// EWD840_anim.cfg: not translated: AnimInv fails once termination is detected after 20 steps, to end TLC's trace
// for an animation; P has no count of steps
