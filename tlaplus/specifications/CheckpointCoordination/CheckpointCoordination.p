// CheckpointCoordination.tla as P: a Node machine per replica and an Rsl machine for the replicated state library: the
// chosen log (TLA's replicated logs agree where set, so one log; a node reads an entry by eFetch), Leader,
// TimeoutCounter, LatestCheckpoint's counter, which nodes are up and their LastVotePayload. A node steps on its own
// (eAct): it fails or recovers, executes the next entry (ProcessReplicatedRequest), asks to be elected, starts or
// finishes a checkpoint; a leader proposes a lease to a prospect, which Rsl appends if ShouldReplaceLease holds of the
// leader's lease. P differs where TLA's steps read or write two places at once: a node waits for Rsl to take its
// failure, recovery or finished checkpoint; Rsl takes no proposal or read until the leader holds the lease it just
// appended; a timeout (TriggerTimeout) takes effect once Rsl has told each node in turn, which drops the lease it
// voids, as the README's secondaries abort before the primary times out (a node finishing a checkpoint hears of it
// after). Links never fail: a failed one only blocks a step (quorum, Connected) or delays an entry, as nodes fetch
// them; quorum is a majority of nodes up. A leader doesn't execute entries (it would change only its counter, reset on
// failure). Nodes announce their checkpoint state and Rsl its timeouts for the PTst's SafetyInvariant.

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
init-condition M() >= 1;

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

    // ShouldReplaceLease: the lease timed out, or its node reported a checkpoint after it
    fun ShouldReplaceLease(lnode: machine, lcounter: int): bool {
        return lcounter < timeout || (lnode in up && lcounter < Payload(lnode));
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

Lemma setup {
    invariant node_set: forall (m: machine) :: m in nodes() == m is Node;
    invariant one_rsl: rsl() is Rsl && forall (r: Rsl) :: r == rsl();
    invariant some_node: exists (m: machine) :: m in nodes();
}
Lemma routing {
    invariant elect_to: forall (e: eElect, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant propose_to: forall (e: ePropose, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant leased_to: forall (e: eLeased, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant fetch_to: forall (e: eFetch, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant down_to: forall (e: eDown, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant up_to: forall (e: eUp, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant done_to: forall (e: eDone, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant timedout_to: forall (e: eTimedOut, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant tick_to: forall (e: eTick, m: machine) :: sent e && e targets m ==> m == rsl();
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Node;
    invariant elected_to: forall (e: eElected, m: machine) :: sent e && e targets m ==> m is Node;
    invariant notelected_to: forall (e: eNotElected, m: machine) :: sent e && e targets m ==> m is Node;
    invariant proposed_to: forall (e: eProposed, m: machine) :: sent e && e targets m ==> m is Node;
    invariant refused_to: forall (e: eRefused, m: machine) :: sent e && e targets m ==> m is Node;
    invariant entry_to: forall (e: eEntry, m: machine) :: sent e && e targets m ==> m is Node;
    invariant noentry_to: forall (e: eNoEntry, m: machine) :: sent e && e targets m ==> m is Node;
    invariant downok_to: forall (e: eDownOk, m: machine) :: sent e && e targets m ==> m is Node;
    invariant recovered_to: forall (e: eRecovered, m: machine) :: sent e && e targets m ==> m is Node;
    invariant doneok_to: forall (e: eDoneOk, m: machine) :: sent e && e targets m ==> m is Node;
    invariant timeout_to: forall (e: eTimeout, m: machine) :: sent e && e targets m ==> m is Node;
}
// Every request a node sends waits in a state of its own for one reply
Lemma requests {
    invariant fetch_wait: forall (e: eFetch) :: inflight e ==> e.n is Fetching && e.index == e.n.exec;
    invariant entry_wait: forall (e: eEntry, n: Node) :: inflight e && e targets n ==> n is Fetching;
    invariant none_wait: forall (e: eNoEntry, n: Node) :: inflight e && e targets n ==> n is Fetching;
    invariant fetch_one: forall (e: eFetch, f: eFetch, g: eEntry, h: eNoEntry, n: Node) :: inflight e && e.n == n ==>
        (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n) && !(inflight h && h targets n);
    invariant entry_one: forall (e: eEntry, f: eEntry, h: eNoEntry, n: Node) :: inflight e && e targets n ==>
        (inflight f && f targets n ==> e == f) && !(inflight h && h targets n);
    invariant none_one: forall (e: eNoEntry, f: eNoEntry, n: Node) :: inflight e && e targets n && inflight f &&
        f targets n ==> e == f;

    invariant elect_wait: forall (e: eElect) :: inflight e ==> e.n is Electing && e.exec == e.n.exec;
    invariant elected_wait: forall (e: eElected, n: Node) :: inflight e && e targets n ==> n is Electing;
    invariant refused_wait: forall (e: eNotElected, n: Node) :: inflight e && e targets n ==> n is Electing;
    invariant elect_one: forall (e: eElect, f: eElect, g: eElected, h: eNotElected, n: Node) :: inflight e &&
        e.n == n ==> (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n) &&
        !(inflight h && h targets n);
    invariant elected_one: forall (e: eElected, f: eElected, h: eNotElected, n: Node) :: inflight e &&
        e targets n ==> (inflight f && f targets n ==> e == f) && !(inflight h && h targets n);
    invariant notelected_one: forall (e: eNotElected, f: eNotElected, n: Node) :: inflight e && e targets n &&
        inflight f && f targets n ==> e == f;

    invariant propose_wait: forall (e: ePropose) :: inflight e ==> e.n is Proposing && e.has == e.n.has &&
        e.lnode == e.n.lnode && e.lcounter == e.n.lcounter && e.prospect is Node;
    invariant proposed_wait: forall (e: eProposed, n: Node) :: inflight e && e targets n ==> n is Proposing;
    invariant refusal_wait: forall (e: eRefused, n: Node) :: inflight e && e targets n ==> n is Proposing;
    invariant propose_one: forall (e: ePropose, f: ePropose, g: eProposed, h: eRefused, n: Node) :: inflight e &&
        e.n == n ==> (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n) &&
        !(inflight h && h targets n);
    invariant proposed_one: forall (e: eProposed, f: eProposed, h: eRefused, n: Node) :: inflight e &&
        e targets n ==> (inflight f && f targets n ==> e == f) && !(inflight h && h targets n);
    invariant refusal_one: forall (e: eRefused, f: eRefused, n: Node) :: inflight e && e targets n && inflight f &&
        f targets n ==> e == f;

    invariant done_wait: forall (e: eDone) :: inflight e ==> e.n is Finishing && e.exec == e.n.exec;
    invariant doneok_wait: forall (e: eDoneOk, n: Node) :: inflight e && e targets n ==> n is Finishing;
    invariant done_one: forall (e: eDone, f: eDone, g: eDoneOk, n: Node) :: inflight e && e.n == n ==>
        (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n);
    invariant doneok_one: forall (e: eDoneOk, f: eDoneOk, n: Node) :: inflight e && e targets n && inflight f &&
        f targets n ==> e == f;

    invariant down_wait: forall (e: eDown) :: inflight e ==> e.n is Failing;
    invariant downok_wait: forall (e: eDownOk, n: Node) :: inflight e && e targets n ==> n is Failing;
    invariant down_one: forall (e: eDown, f: eDown, g: eDownOk, n: Node) :: inflight e && e.n == n ==>
        (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n);
    invariant downok_one: forall (e: eDownOk, f: eDownOk, n: Node) :: inflight e && e targets n && inflight f &&
        f targets n ==> e == f;

    invariant up_wait: forall (e: eUp) :: inflight e ==> e.n is Recovering;
    invariant recovered_wait: forall (e: eRecovered, n: Node) :: inflight e && e targets n ==> n is Recovering;
    invariant up_one: forall (e: eUp, f: eUp, g: eRecovered, n: Node) :: inflight e && e.n == n ==>
        (inflight f && f.n == n ==> e == f) && !(inflight g && g targets n);
    invariant recovered_one: forall (e: eRecovered, f: eRecovered, n: Node) :: inflight e && e targets n &&
        inflight f && f targets n ==> e == f;
}
// Rsl's own state; before it starts no node has heard from it
Lemma service {
    invariant fresh: rsl() is Start ==> forall (n: Node) :: !(n is Start) ==> n.exec == 1 && n.told == 1 &&
        !n.has && !n.can && !n.taking && !n.leading && (n is Up || n is Fetching || n is Electing || n is Failing);
    invariant fresh_entry: forall (e: eEntry) :: rsl() is Start ==> !inflight e;
    invariant fresh_noentry: forall (e: eNoEntry) :: rsl() is Start ==> !inflight e;
    invariant fresh_elected: forall (e: eElected) :: rsl() is Start ==> !inflight e;
    invariant fresh_notelected: forall (e: eNotElected) :: rsl() is Start ==> !inflight e;
    invariant fresh_downok: forall (e: eDownOk) :: rsl() is Start ==> !inflight e;
    invariant fresh_timeout: forall (e: eTimeout) :: rsl() is Start ==> !inflight e;
    invariant fresh_tick: forall (e: eTick) :: rsl() is Start ==> !inflight e;
    invariant counters: !(rsl() is Start) ==> 1 <= rsl().timeout && rsl().timeout <= rsl().next &&
        1 <= rsl().ckpt && rsl().ckpt <= rsl().next && (rsl() is TimingOut ==> rsl().timeout < rsl().next);
    invariant chosen: forall (i: int) :: !(rsl() is Start) ==> (i in rsl().log == (1 <= i && i < rsl().next)) &&
        (i in rsl().log ==> rsl().log[i] is Node);
    invariant leader_node: !(rsl() is Start) && rsl().leader != default(machine) ==> rsl().leader is Node;
    invariant execs: forall (n: Node) :: !(n is Start) ==> 1 <= n.exec && (!(rsl() is Start) ==> n.exec <= rsl().next);
    invariant payloads: forall (m: machine) :: !(rsl() is Start) && m in rsl().payload ==> m is Node &&
        1 <= rsl().payload[m] && rsl().payload[m] <= rsl().ckpt;
    invariant payload_exec: forall (n: Node) :: !(rsl() is Start) && n in rsl().payload ==> !(n is Start) &&
        !(n is Down) && !(n is Recovering) && (n is Failing || rsl().payload[n] <= n.exec);
    invariant downok_out: forall (e: eDownOk, n: Node) :: inflight e && e targets n ==> !(rsl() is Start) &&
        !(n in rsl().payload) && rsl().leader != n;
    invariant recovered_ckpt: forall (e: eRecovered) :: inflight e ==> !(rsl() is Start) && 1 <= e.ckpt &&
        e.ckpt <= rsl().ckpt;
    invariant doneok_ckpt: forall (e: eDoneOk, n: Node) :: inflight e && e targets n ==> !(rsl() is Start) &&
        n.exec <= rsl().ckpt;
    invariant fetch_index: forall (e: eEntry, n: Node) :: inflight e && e targets n ==> !(rsl() is Start) &&
        n.exec < rsl().next && e.prospect == rsl().log[n.exec] &&
        (rsl() is Committing ==> n.exec + 1 < rsl().next);
    invariant lost: forall (n: Node) :: !(n is Start) && (n is Failing || n is Down || n is Recovering) ==>
        n.exec == 1 && !n.has && !n.can && !n.taking && !n.leading;
    invariant finishing: forall (n: Node) :: n is Finishing ==> !n.has && !n.can && !n.taking && !n.leading;
}
// A timeout round: Rsl tells one node at a time; a node told knows the new counter and holds no lease it voids
Lemma round {
    invariant timeout_one: forall (e: eTimeout, f: eTimeout, g: eTimedOut) :: inflight e ==> (inflight f ==> e == f) &&
        !inflight g;
    invariant timedout_one: forall (e: eTimedOut, f: eTimedOut) :: inflight e && inflight f ==> e == f;
    invariant timeout_to: forall (e: eTimeout, n: Node) :: inflight e && e targets n ==> rsl() is TimingOut &&
        e.t == rsl().timeout && n in rsl().waiting;
    invariant timeout_node: forall (e: eTimeout, m: machine) :: inflight e && e targets m ==> m is Node;
    invariant timedout_from: forall (e: eTimedOut) :: inflight e ==> rsl() is TimingOut && e.n in rsl().waiting &&
        !(e.n is Start) && e.n.told == rsl().timeout + 1 && (e.n.can ==> e.n.lcounter > rsl().timeout);
    invariant waiting_nodes: forall (m: machine) :: rsl() is TimingOut && m in rsl().waiting ==> m is Node;
    invariant serving_told: forall (n: Node) :: !(n is Start) && !(rsl() is Start) && !(rsl() is TimingOut) ==>
        n.told == rsl().timeout;
    invariant timing_told: forall (n: Node) :: !(n is Start) && rsl() is TimingOut ==>
        (n.told == rsl().timeout || n.told == rsl().timeout + 1) &&
        (n.told == rsl().timeout + 1 ==> (n.can ==> n.lcounter > rsl().timeout)) &&
        (!(n in rsl().waiting) ==> n.told == rsl().timeout + 1);
    invariant unstarted: forall (n: Node) :: n is Start && !(rsl() is Start) ==> rsl().timeout == 1 &&
        (rsl() is TimingOut ==> n in rsl().waiting) && !(n in rsl().payload) && rsl().leader != n;
    invariant ticks_out: forall (e: eTick) :: inflight e ==> !(rsl() is TimingOut);
    invariant tick_one: forall (e: eTick, f: eTick) :: inflight e && inflight f ==> e == f;
}
// The leader: elected once caught up, holding the lease of the last entry or none when that one is void or done
Lemma leaders {
    invariant leading_leader: forall (n: Node) :: !(n is Start) && n.leading ==> !(rsl() is Start) &&
        rsl().leader == n && (n is Leading || n is Proposing);
    invariant leaders_lead: forall (n: Node) :: n is Leading || n is Proposing ==> n.leading;
    invariant propose_leader: forall (e: ePropose) :: inflight e ==> e.n.leading;
    invariant proposed_index: forall (e: eProposed, n: Node) :: inflight e && e targets n ==> rsl() is Committing &&
        n.leading && 1 <= e.index && e.index + 1 == rsl().next && e.prospect == rsl().log[e.index];
    invariant refused_serving: forall (e: eRefused) :: inflight e ==> !(rsl() is Start) && !(rsl() is Committing);
    invariant leased_one: forall (e: eLeased, f: eLeased, g: eProposed) :: inflight e ==> (inflight f ==> e == f) &&
        !inflight g && rsl() is Committing;
    invariant committing: rsl() is Committing ==> forall (n: Node) :: !(n is Start) && n.leading ==>
        (n is Proposing || (n.has && n.lcounter + 1 == rsl().next && n.lnode == rsl().log[n.lcounter]));
    invariant leased_lease: forall (e: eLeased, n: Node) :: inflight e && n.leading && !(n is Start) ==> n.has &&
        n.lcounter + 1 == rsl().next && n.lnode == rsl().log[n.lcounter];
    invariant committing_pending: forall (n: Node) :: rsl() is Committing && n is Proposing && n.leading &&
        !(n.has && n.lcounter + 1 == rsl().next) ==> forall (e: eLeased) :: !inflight e;
    invariant elected_leader: forall (e: eElected, n: Node) :: inflight e && e targets n ==> !(rsl() is Start) &&
        !(rsl() is Committing) && rsl().leader == n && n.exec == rsl().next &&
        (n.has ==> n.lcounter + 1 == rsl().next && n.lnode == rsl().log[n.lcounter]) &&
        (!n.has && rsl().next > 1 ==> rsl().next - 1 < rsl().timeout || rsl().ckpt >= rsl().next);
    invariant lease_entry: forall (n: Node) :: !(n is Start) && n.has ==> !(rsl() is Start) && 1 <= n.lcounter &&
        n.lcounter < rsl().next && n.lnode == rsl().log[n.lcounter] && (!n.leading ==> n.lcounter + 1 == n.exec);
    invariant leader_lease: forall (n: Node) :: !(n is Start) && n.leading && n.has ==>
        n.lcounter + 1 == rsl().next || (rsl() is Committing && n is Proposing);
    invariant leader_void: forall (n: Node) :: !(n is Start) && n.leading && !n.has && rsl().next > 1 ==>
        rsl().next - 1 < rsl().timeout || rsl().ckpt >= rsl().next || (rsl() is Committing && n is Proposing);
    invariant caught_up_void: forall (n: Node) :: !(n is Start) && !(rsl() is Start) &&
        (n is Up || n is Fetching || n is Electing) && n.exec == rsl().next && !n.has && rsl().next > 1 ==>
        rsl().next - 1 < n.told || rsl().ckpt >= rsl().next;
}
// The lease holder: the node the last entry names, while that entry hasn't timed out or been checkpointed; an entry
// replaced before it timed out was checkpointed, its node past it until it fails and recovers past it
Lemma leases {
    invariant holder: forall (n: Node) :: !(n is Start) && n.can ==> !(rsl() is Start) && !(rsl() is Committing) &&
        n.has && n.lnode == n && n.lcounter + 1 == rsl().next && n.lcounter >= rsl().timeout && !n.leading &&
        rsl().ckpt <= n.lcounter && (n in rsl().payload ==> rsl().payload[n] <= n.lcounter) &&
        (n is Up || n is Fetching || n is Electing);
    invariant taking_can: forall (n: Node) :: !(n is Start) && n.taking ==> n.can && n is Up;
    invariant done_last: forall (e: eDone) :: inflight e ==> !(rsl() is Start) && !(rsl() is Committing) &&
        e.exec == rsl().next && rsl().log[e.exec - 1] == e.n && rsl().ckpt < e.exec &&
        e.exec - 1 >= rsl().timeout &&
        (rsl() is TimingOut && e.n.told == rsl().timeout + 1 ==> e.exec - 1 > rsl().timeout);
    invariant done_none: forall (e: eDone, n: Node) :: inflight e && !(n is Start) ==> !n.can;
    invariant passed: forall (i: int, n: Node) :: !(rsl() is Start) && rsl().timeout <= i && i + 1 < rsl().next &&
        rsl().log[i] == n ==> rsl().ckpt > i &&
        (n is Failing || n is Down || n is Recovering || (!(n is Start) && n.exec > i));
    invariant passed_recover: forall (i: int, n: Node, e: eRecovered) :: !(rsl() is Start) && rsl().timeout <= i &&
        i + 1 < rsl().next && rsl().log[i] == n && inflight e && e targets n ==> e.ckpt > i;
    invariant checkpointed: forall (n: Node) :: !(rsl() is Start) && rsl().next > 1 && rsl().ckpt >= rsl().next &&
        rsl().log[rsl().next - 1] == n ==> (n is Failing || n is Down || n is Recovering ||
        (!(n is Start) && n.exec >= rsl().next));
    invariant checkpointed_recover: forall (n: Node, e: eRecovered) :: !(rsl() is Start) && rsl().next > 1 &&
        rsl().ckpt >= rsl().next && rsl().log[rsl().next - 1] == n && inflight e && e targets n ==>
        e.ckpt >= rsl().next;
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

// MCCheckpointCoordination.cfg: INVARIANTS TypeInvariant SafetyInvariant, for three nodes and Majority = 2 (the proof is
// for any number). Not proved: MaxLog and MaxNat bound TLC's search only.
Proof MCCheckpointCoordination_cfg {
    prove setup, routing, requests, service, round, leaders, leases, Safety, TypeOK;
}
