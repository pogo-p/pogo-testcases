// MCCheckpointCoordinationFailure.cfg as P: CheckpointCoordination.p with its mistake: ShouldReplaceLease also lets the
// leader replace a lease it holds itself, before its checkpoint is over. It fails, as upstream: a node executes its lease's
// entry, is elected, replaces that lease with one for another node, fails, recovers and executes its entry again, so both
// can checkpoint. Only that rule is changed, and the proof is cut to the theorems. TLC's trace of 12 steps over three nodes
// takes 41 here over two, as a request and its answer are steps of their own.
// verify: strategy=search machines=3 depth=1 explore=10000000 search-timeout=30

event eAct; // a node's next step of its own
event eElect: (n: Node, exec: int);
event eElected;
event eNotElected;
event ePropose: (n: Node, prospect: machine, has: bool, lnode: machine, lcounter: int);
event eProposed: (prospect: machine, index: int);
event eRefused;
event eLeased; // the leader holds the lease it proposed
event eFetch: (n: Node, index: int);
event eEntry: (prospect: machine);
event eNoEntry;
event eDown: (n: Node);
event eDownOk;
event eUp: (n: Node);
event eRecovered: (ckpt: int);
event eDone: (n: Node, exec: int);
event eDoneOk;
event eTimeout: (t: int);
event eTimedOut: (n: Node);
event eTick; // Rsl's next timeout, maybe
event eState: (n: Node, leader: bool, has: bool, lnode: machine, lcounter: int, can: bool, taking: bool);
event eTimeoutAt: (t: int);

pure nodes(): set[machine];
pure rsl(): Rsl;
pure M(): int; // Majority
init-condition forall (m: machine) :: m in nodes() == m is Node;
init-condition rsl() is Rsl && forall (r: Rsl) :: r == rsl();
init-condition exists (m: machine) :: m in nodes();
init-condition M() == 2;
// one initial state: every variable at its default, as P starts them
init-condition forall (n: Node) :: n.exec == 0 && n.told == 0 && n.lcounter == 0 && n.lnode == default(machine) &&
    !n.has && !n.can && !n.taking && !n.leading;
init-condition forall (r: Rsl) :: r.leader == default(machine) && r.log == default(map[int, machine]) && r.next == 0 &&
    r.timeout == 0 && r.ckpt == 0 && r.up == default(set[machine]) && r.payload == default(map[machine, int]) &&
    r.waiting == default(set[machine]);

machine Node {
    var exec: int;      // ExecutionCounter
    var has: bool;      // CurrentLease /= NoCheckpointLease
    var lnode: machine; // CurrentLease.node
    var lcounter: int;  // CurrentLease.counter
    var can: bool;      // CanTakeCheckpoint
    var taking: bool;   // IsTakingCheckpoint
    var leading: bool;  // Leader = this
    var told: int;      // TimeoutCounter, as Rsl last told
    start state Start {
        defer eTimeout;
        entry {
            exec = 1;
            told = 1;
            leading = false;
            has = false;
            lnode = default(machine);
            lcounter = 0;
            can = false;
            taking = false;
            send this, eAct;
            goto Up;
        }
    }
    state Up {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eAct do {
            if ($) {
                Fail();
            } else if (!taking && $) {
                send rsl(), eFetch, (n = this, index = exec);
                goto Fetching;
            } else if (!taking && $) { // ElectLeader
                send rsl(), eElect, (n = this, exec = exec);
                goto Electing;
            } else if (can && !taking && $) { // StartCheckpoint
                taking = true;
                Announce();
                send this, eAct;
            } else if (taking && $) { // FinishCheckpoint
                has = false;
                can = false;
                taking = false;
                Announce();
                send rsl(), eDone, (n = this, exec = exec);
                goto Finishing;
            } else {
                send this, eAct;
            }
        }
    }
    state Fetching { // ProcessReplicatedRequest, by a node not the leader
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eEntry do (m: (prospect: machine)) {
            var void: bool;
            void = exec < told; // timed out
            can = m.prospect == this && !void;
            has = !void;
            if (has) {
                lnode = m.prospect;
                lcounter = exec;
            }
            exec = exec + 1;
            Announce();
            send this, eAct;
            goto Up;
        }
        on eNoEntry do {
            send this, eAct;
            goto Up;
        }
    }
    state Electing {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eElected do {
            can = false;
            leading = true;
            Announce();
            send this, eAct;
            goto Leading;
        }
        on eNotElected do {
            send this, eAct;
            goto Up;
        }
    }
    state Leading {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eAct do {
            var p: machine;
            p = choose(nodes());
            if ($) {
                Fail();
            } else if (p != this && $) { // SendReplicatedRequest
                send rsl(), ePropose, (n = this, prospect = p, has = has, lnode = lnode, lcounter = lcounter);
                goto Proposing;
            } else {
                send this, eAct;
            }
        }
    }
    state Proposing {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eProposed do (m: (prospect: machine, index: int)) {
            has = true;
            lnode = m.prospect;
            lcounter = m.index;
            Announce();
            send rsl(), eLeased;
            send this, eAct;
            goto Leading;
        }
        on eRefused do {
            send this, eAct;
            goto Leading;
        }
    }
    state Finishing { // a timeout is heard after Rsl has the checkpoint
        defer eTimeout;
        on eDoneOk do {
            send this, eAct;
            goto Up;
        }
    }
    state Failing {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eDownOk do {
            send this, eAct;
            goto Down;
        }
    }
    state Down {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eAct do {
            if ($) { // NodeRecovery
                send rsl(), eUp, (n = this,);
                goto Recovering;
            } else {
                send this, eAct;
            }
        }
    }
    state Recovering {
        on eTimeout do (m: (t: int)) {
            Expire(m.t);
        }
        on eRecovered do (m: (ckpt: int)) {
            exec = m.ckpt;
            send this, eAct;
            goto Up;
        }
    }

    // NodeFailure: volatile state is lost
    fun Fail() {
        exec = 1;
        leading = false;
        has = false;
        can = false;
        taking = false;
        Announce();
        send rsl(), eDown, (n = this,);
        goto Failing;
    }
    // TriggerTimeout, as this node sees it: a lease issued at t or before is void
    fun Expire(t: int) {
        told = t + 1;
        if (!(lcounter > t)) {
            can = false;
            taking = false;
        }
        Announce();
        send rsl(), eTimedOut, (n = this,);
    }
    fun Announce() {
        announce eState, (n = this, leader = leading, has = has, lnode = lnode, lcounter = lcounter, can = can,
            taking = taking);
    }
}

machine Rsl {
    var leader: machine;          // NoNode as null
    var log: map[int, machine];   // the chosen entries, 1 to next - 1
    var next: int;                // FirstOpenIndex
    var timeout: int;             // TimeoutCounter
    var ckpt: int;                // LatestCheckpoint.counter
    var up: set[machine];
    var payload: map[machine, int]; // LastVotePayload where it isn't 1
    var waiting: set[machine];    // nodes not yet told of the timeout
    start state Start {
        entry {
            leader = default(machine);
            log = default(map[int, machine]);
            next = 1;
            timeout = 1;
            ckpt = 1;
            up = nodes();
            payload = default(map[machine, int]);
            waiting = default(set[machine]);
            send this, eTick;
            goto Serving;
        }
    }
    state Serving {
        on eTick do {
            if (timeout < next && $) { // TriggerTimeout
                waiting = nodes();
                send choose(waiting), eTimeout, (t = timeout,);
                goto TimingOut;
            } else {
                send this, eTick;
            }
        }
        on eElect do (m: (n: Node, exec: int)) { // ElectLeader: none elected, a majority up, the node caught up
            if (leader == default(machine) && m.exec == next && sizeof(up) >= M()) {
                leader = m.n;
                send m.n, eElected;
            } else {
                send m.n, eNotElected;
            }
        }
        on ePropose do (m: (n: Node, prospect: machine, has: bool, lnode: machine, lcounter: int)) {
            if (m.n == leader && m.prospect in up && sizeof(up) >= M() &&
                (!m.has || ShouldReplaceLease(m.lnode, m.lcounter))) {
                log[next] = m.prospect;
                send m.n, eProposed, (prospect = m.prospect, index = next);
                next = next + 1;
                goto Committing;
            } else {
                send m.n, eRefused;
            }
        }
        on eFetch do (m: (n: Node, index: int)) {
            if (m.index < next) {
                send m.n, eEntry, (prospect = log[m.index],);
            } else {
                send m.n, eNoEntry;
            }
        }
        on eDown do (m: (n: Node)) {
            Down(m.n);
        }
        on eUp do (m: (n: Node)) {
            Up(m.n);
        }
        on eDone do (m: (n: Node, exec: int)) {
            Done(m.n, m.exec);
        }
    }
    state Committing { // until the leader holds the lease it proposed, as TLA's SendReplicatedRequest is one step
        defer eTick, eElect, ePropose, eFetch; // and no checkpoint is finishing: the lease replaced wasn't held
        on eLeased do {
            goto Serving;
        }
        on eDown do (m: (n: Node)) {
            Down(m.n);
        }
        on eUp do (m: (n: Node)) {
            Up(m.n);
        }
    }
    state TimingOut {
        defer eElect, ePropose, eFetch;
        on eTimedOut do (m: (n: Node)) {
            waiting -= (m.n);
            if (waiting == default(set[machine])) {
                timeout = timeout + 1;
                announce eTimeoutAt, (t = timeout,);
                send this, eTick;
                goto Serving;
            } else {
                send choose(waiting), eTimeout, (t = timeout,);
            }
        }
        on eDown do (m: (n: Node)) {
            Down(m.n);
        }
        on eUp do (m: (n: Node)) {
            Up(m.n);
        }
        on eDone do (m: (n: Node, exec: int)) {
            Done(m.n, m.exec);
        }
    }

    // ShouldReplaceLease: the lease timed out, or its node reported a checkpoint after it, or (the mistake) leads
    fun ShouldReplaceLease(lnode: machine, lcounter: int): bool {
        return lcounter < timeout || (lnode in up && lcounter < Payload(lnode)) || lnode == leader;
    }
    fun Down(n: Node) { // NodeFailure
        up -= (n);
        payload -= (n);
        if (leader == n) {
            leader = default(machine);
        }
        send n, eDownOk;
    }
    fun Up(n: Node) { // NodeRecovery
        up += (n);
        payload -= (n);
        send n, eRecovered, (ckpt = ckpt,);
    }
    fun Done(n: Node, exec: int) { // FinishCheckpoint
        payload[n] = exec;
        ckpt = exec;
        send n, eDoneOk;
    }
    fun Payload(n: machine): int {
        if (n in payload) {
            return payload[n];
        }
        return 1;
    }
}

// SafetyInvariant, over the nodes' own state as TLA states it
Theorem Safety {
    invariant leader_cannot: forall (n: Node) :: !(n is Start) && n.leading ==> !n.can && !n.taking;
    invariant no_lease_none: forall (l: Node, n: Node) :: !(l is Start) && !(n is Start) && l.leading && !l.has ==>
        !n.can && !n.taking;
    invariant lease_only: forall (l: Node, n: Node) :: !(l is Start) && !(n is Start) && l.leading && l.has &&
        (n.can || n.taking) ==> l.lnode == n;
    invariant one_can: forall (a: Node, b: Node) :: !(a is Start) && !(b is Start) && a.can && b.can ==> a == b;
    invariant one_taking: forall (a: Node, b: Node) :: !(a is Start) && !(b is Start) && a.taking && b.taking ==>
        a == b;
    invariant can_lease: forall (n: Node) :: !(n is Start) && n.can ==> n.has && n.lnode == n &&
        n.lcounter >= rsl().timeout;
}
// TypeInvariant: counters are log indexes, the leader a node or none, a lease names a node
Theorem TypeOK {
    invariant indexes: !(rsl() is Start) ==> 1 <= rsl().timeout && 1 <= rsl().ckpt && 1 <= rsl().next;
    invariant node_execs: forall (n: Node) :: !(n is Start) ==> 1 <= n.exec;
    invariant leader_type: !(rsl() is Start) && rsl().leader != default(machine) ==> rsl().leader is Node;
    invariant lease_type: forall (n: Node) :: !(n is Start) && n.has ==> n.lnode is Node && 1 <= n.lcounter;
}

// MCCheckpointCoordinationFailure.cfg: INVARIANTS TypeInvariant SafetyInvariant, with Majority = 2
Proof MCCheckpointCoordinationFailure_cfg {
    prove Safety, TypeOK;
}
