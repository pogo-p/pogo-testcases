// EWD998.tla as P: a Node machine per node of a ring, the token an eToken message, and basic messages eWork. A node
// steps by an eStep it sends itself while it has something to do: an active node sends work or turns passive, a
// passive holder passes the token on (q plus its counter, blackened if the node is black) and turns white, and node
// 0 (leader()) starts a probe when the last was not conclusive, or announces eDetected when it was. The token goes
// from a node to pred(node), N-1 down to 0. TLA's terminationDetected is node 0's check, made when the token or a
// turn to passive reaches it; Environment's steps are announced for PTst's specs (eAwake, eReceived, eIdle).

event eStep;
event eWork;
event eToken: (q: int, black: bool);
event eAwake: (n: Node, active: bool); // a node's start
event eReceived: (n: Node);            // RecvMsg
event eIdle: (n: Node);                // Deactivate
event eDetected;

// The ring: rank(n) is TLA's n, leader() is node 0 and the token goes to pred(n), rank(n) - 1, or from 0 to N-1
pure leader(): Node;
pure pred(n: Node): Node;
pure rank(n: Node): int;
pure nodes(): set[Node];       // Node
pure tokenAt(): Node;          // where the token starts
init-condition leader() is Node && rank(leader()) == 0 && tokenAt() is Node;
init-condition forall (n: Node) :: n in nodes() && pred(n) is Node && rank(n) >= 0;
init-condition forall (n: Node) :: n != leader() ==> rank(pred(n)) == rank(n) - 1;
init-condition forall (n: Node) :: rank(n) <= rank(pred(leader()));
init-condition forall (n: Node, m: Node) :: rank(n) == rank(m) ==> n == m;
init-condition !(default(Node) in nodes());

machine Node {
    var active: bool;
    var black: bool;   // color
    var counter: int;
    var holding: bool; // token.pos = self
    var tq: int;       // the token's q and color while held
    var tblack: bool;
    var stepping: bool; // an eStep is on its way
    var detected: bool;

    start state Start {
        entry {
            active = $;
            black = $;
            counter = 0;
            holding = this == tokenAt();
            tq = 0;
            tblack = true;
            stepping = false;
            detected = false;
            announce eAwake, (n = this, active = active);
            Wake();
            goto Running;
        }
    }
    state Running {
        on eStep do {
            stepping = false;
            if (holding && CanPass() && (!active || $)) {
                Pass();
            } else if (active) {
                if ($) {
                    SendMsg();
                } else {
                    active = false;
                    announce eIdle, (n = this,);
                }
            }
            Wake();
        }
        on eWork do { // RecvMsg
            counter = counter - 1;
            black = true;
            active = true;
            announce eReceived, (n = this,);
            Wake();
        }
        on eToken do (t: (q: int, black: bool)) {
            holding = true;
            tq = t.q;
            tblack = t.black;
            Wake();
        }
    }

    // InitiateProbe at node 0, any time the last round was not conclusive; PassToken elsewhere, once passive
    fun CanPass(): bool {
        if (this == leader()) {
            return tblack || black || counter + tq > 0;
        }
        return !active;
    }
    fun Pass() {
        if (this == leader()) {
            send pred(this), eToken, (q = 0, black = false);
        } else {
            send pred(this), eToken, (q = tq + counter, black = tblack || black);
        }
        black = false;
        holding = false;
    }
    // SendMsg to any other node
    fun SendMsg() {
        var others: set[Node];
        others = nodes();
        others -= (this);
        if (sizeof(others) > 0) {
            counter = counter + 1;
            send choose(others), eWork;
        }
    }
    // step again while there is something to do; node 0 checks for termination
    fun Wake() {
        if (holding && this == leader() && !detected && !active && !black && !tblack && tq + counter == 0) {
            detected = true;
            announce eDetected;
        }
        if (!stepping && (active || (holding && CanPass()))) {
            stepping = true;
            send this, eStep;
        }
    }
}

// The ring, as the init conditions say
Lemma ring {
    invariant leader_node: leader() is Node && rank(leader()) == 0 && tokenAt() is Node;
    invariant preds: forall (n: Node) :: n in nodes() && pred(n) is Node && rank(n) >= 0;
    invariant members: !(default(Node) in nodes());
}
// TypeOK: there is one token, held by one node or on its way to one
Theorem TypeOK {
    invariant step_to: forall (e: eStep, n: machine) :: inflight e && e targets n ==> n is Node;
    invariant step_running: forall (e: eStep, n: Node) :: inflight e && e targets n ==> n is Running && n.stepping;
    invariant one_step: forall (e: eStep, f: eStep, n: machine) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant token_to: forall (e: eToken, n: machine) :: sent e && e targets n ==> n is Node;
    invariant held_once: forall (n: Node, m: Node) :: n is Running && m is Running && n.holding && m.holding ==>
        n == m;
    invariant held_or_moving: forall (n: Node, e: eToken) :: n is Running && n.holding ==> !inflight e;
    invariant one_moving: forall (e: eToken, f: eToken) :: inflight e && inflight f ==> e == f;
    invariant somewhere: (exists (n: Node) :: (n is Start && n == tokenAt()) || (n is Running && n.holding)) ||
        exists (e: eToken) :: inflight e;
    invariant start_held: forall (n: Node, e: eToken) :: n is Start && n == tokenAt() ==> !inflight e &&
        forall (m: Node) :: m is Running ==> !m.holding;
}

// EWD998.cfg: INVARIANTS TypeOK, Inv and TerminationDetection, PROPERTIES Liveness and TDSpec, for N = 4;
// EWD998Small.cfg the same for N = 3. TypeOK is proved here, for any ring. Not proved: Inv and TerminationDetection
// add counters over ranges of the ring and count the messages in flight, sums a first-order proof can't state;
// PTst's specs check TerminationDetection, with Liveness and TDSpec (AsyncTerminationDetection's Safe and Live).
Proof EWD998_cfg {
    prove ring, TypeOK;
}
Proof EWD998Small_cfg {
    prove ring, TypeOK;
}
// EWD998_proof.tla: TypeCorrect, as above; Invariance, Safety and TerminationDetectionInv are of Inv (sums, as above),
// Live and Refinement are PTst's
Proof EWD998_proof {
    prove ring, TypeOK;
}

// EWD998Chan.cfg: TypeOK, and PROPERTY EWD998Spec, that EWD998 with its token and messages in channels refines
// EWD998. The P program is that channel form, so the refinement is EWD998's checks, in PTst.
Proof EWD998Chan_cfg {
    prove ring, TypeOK;
}
// EWD998ChanID.cfg: the channel form for nodes with ids, here P's machines: EWD998Safe (TerminationDetection) and
// EWD998Live are PTst's; Max3TokenRounds bounds TLC's search and checks nothing of the algorithm
Proof EWD998ChanID_cfg {
    prove ring, TypeOK;
}
// EWD998PCal.cfg: PROPERTY EWD998Spec, that EWD998 in PlusCal refines EWD998; P has one program for both
Proof EWD998PCal_cfg {
    prove ring, TypeOK;
}
// EWD998PCal_proof.tla: TypeCorrect, as above, and Refinement, as EWD998PCal.cfg
Proof EWD998PCal_proof {
    prove ring, TypeOK;
}

// SmokeEWD998.cfg: not translated: EWD998's Inv and TDSpec from random initial states for a while, as PTst's runs do
// SmokeEWD998_SC.cfg: not translated: forks TLC runs of SmokeEWD998 and writes their statistics to a CSV file
// EWD998ChanTrace.cfg: not translated: matches a log of an implementation's run (EWD998ChanTrace.ndjson) to the spec
