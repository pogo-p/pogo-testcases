// MultiPaxos.tla as P: replicas keep one log of client commands, a Paxos instance per slot, with one Prepare phase for all
// slots. A Replica votes, and may lead: TLA's leader = r and balPrepared are the states Following, Preparing and Leading.
// A command is the Client that asks for it, a write (of itself) or a read; pending is what TLA's one queue shares out.
// P differs: a leader sends Prepare and Accept to itself too, rather than answering itself in the same step; it fills
// slots in order, one a step; every replica that applies a command answers its client, who takes the first answer.
// Stricter than TLA: a CommitNotice names the command, as a follower may hold an older ballot's in that slot, and a
// command in the log twice is applied once. Neither shows within upstream's two ballots. Any number of replicas,
// clients, ballots and slots, and any quorums that meet.

type tVote = (bal: int, cmd: Client);

event eTimeout;                                                             // a replica's own: no leader heard
event ePrepare: (bal: int, from: Replica);
event ePrepareReply: (bal: int, votes: map[int, tVote], from: Replica);
event eAccept: (bal: int, slot: int, cmd: Client, from: Replica);
event eAcceptReply: (bal: int, slot: int, from: Replica);
event eCommitNotice: (bal: int, slot: int, cmd: Client, voters: set[machine]);
event ePropose;                                                             // a leader's own: fill the next slot
event eApply;                                                               // a replica's own: apply the next slot
event eRequest: (cmd: Client);
event eReply: (slot: int, value: Client);                                   // the last write before it, null for none

pure replicas(): set[machine];
pure owner(bal: int): Replica; // who may lead a ballot
pure maxBallot(): int;
pure isQuorum(q: set[machine]): bool;
pure isWrite(c: Client): bool;
init-condition forall (m: machine) :: m in replicas() == m is Replica;
init-condition 1 <= maxBallot();
init-condition forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Replica;
init-condition forall (q: set[machine], p: set[machine]) :: isQuorum(q) && isQuorum(p) ==>
    exists (a: Replica) :: a in q && a in p;
init-condition isQuorum(replicas()); // for progress

machine Client {
    start state Asking {
        entry {
            var r: machine;
            foreach (r in replicas())
                invariant forall new (e: event) :: e is eRequest;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in replicas();
            {
                send r, eRequest, (cmd = this,);
            }
        }
        on eReply goto Answered;
    }
    state Answered { ignore eReply; }
}

machine Replica {
    var bal: int;                 // balMaxKnown: the highest ballot promised
    var votes: map[int, tVote];   // per slot, the last vote
    var log: map[int, Client];    // committed
    var applied: int;             // commitUpTo
    var done: set[Client];        // the commands applied
    var value: Client;            // the key's, the last write applied
    var pending: set[Client];
    // what it knows as a leader
    var mine: int;                            // the last ballot it stood for
    var promised: set[machine];
    var replies: map[machine, map[int, tVote]];
    var next: int;                            // the slot to fill
    var todo: set[Client];
    var proposed: map[int, Client];
    var acks: map[int, set[machine]];
    var chosen: set[int];

    start state Start {
        entry {
            send this, eTimeout;
            goto Following;
        }
    }
    state Following {
        on eTimeout do { // BecomeLeader
            var b: int;
            var r: machine;
            b = bal + 1;
            if (mine > bal) {
                b = mine + 1;
            }
            while (b <= maxBallot() && owner(b) != this) {
                b = b + 1;
            }
            if (b > maxBallot() || b <= mine) {
                return;
            }
            mine = b;
            promised = default(set[machine]);
            replies = default(map[machine, map[int, tVote]]);
            next = 1;
            todo = pending;
            proposed = default(map[int, Client]);
            acks = default(map[int, set[machine]]);
            chosen = default(set[int]);
            foreach (r in replicas())
                invariant forall new (e: event) :: e is ePrepare;
                invariant forall new (e: ePrepare) :: e.bal == mine && e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in replicas();
            {
                send r, ePrepare, (bal = mine, from = this);
            }
            goto Preparing;
        }
        on ePrepare do (m: (bal: int, from: Replica)) { Promise(m.bal, m.from); }
        on eAccept do (m: (bal: int, slot: int, cmd: Client, from: Replica)) { Vote(m); }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) { Commit(m.slot, m.cmd); }
        on eApply do { Apply(); }
        on eRequest do (m: (cmd: Client)) { Request(m.cmd); }
        ignore ePrepareReply, eAcceptReply, ePropose;
    }
    state Preparing {
        on ePrepareReply do (m: (bal: int, votes: map[int, tVote], from: Replica)) { // HandlePrepareReplies
            if (m.bal == mine) {
                promised += (m.from);
                replies[m.from] = m.votes;
                if (isQuorum(promised)) {
                    send this, ePropose;
                    goto Leading;
                }
            }
        }
        on ePrepare do (m: (bal: int, from: Replica)) {
            Promise(m.bal, m.from);
            StepDown();
        }
        on eAccept do (m: (bal: int, slot: int, cmd: Client, from: Replica)) {
            Vote(m);
            StepDown();
        }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) { Commit(m.slot, m.cmd); }
        on eApply do { Apply(); }
        on eRequest do (m: (cmd: Client)) { Request(m.cmd); }
        ignore eAcceptReply, ePropose;
    }
    state Leading {
        on ePropose do { // TakeNewRequest, or a vote a promise reported: PeakVotedCmd
            var a: machine;
            var asked: set[machine];
            var peak: tVote;
            var r: machine;
            foreach (a in promised)
                invariant peak.bal >= 0;
                invariant forall (b: machine) :: b in asked && next in replies[b] ==> replies[b][next].bal <= peak.bal;
                invariant forall (b: machine, x: eAcceptReply) :: b in asked && sent x && x.from == b && x.slot == next && x.bal < mine ==>
                    x.bal <= peak.bal;
                invariant peak.bal > 0 ==> peak.bal < mine && exists (g: eAccept) :: sent g && g.bal == peak.bal && g.slot == next && g.cmd == peak.cmd;
                invariant peak.bal > 0 ==> exists (b: machine) :: b in promised && b in replies && next in replies[b] &&
                    replies[b][next] == peak;
            {
                if (a in replies && next in replies[a] && replies[a][next].bal > peak.bal) {
                    peak = replies[a][next];
                }
                asked += (a);
            }
            if (asked != promised) { // never: it tells the proof the loop asked them all
                return;
            }
            if (peak.bal == 0) {
                if (sizeof(todo) == 0) {
                    return;
                }
                peak.cmd = choose(todo);
            }
            todo -= (peak.cmd);
            proposed[next] = peak.cmd;
            foreach (r in replicas())
                // the vote it found was safe to propose: no older proposal of another command can win
                invariant forall (e: eAccept, q: set[machine]) :: sent e && e.slot == next && e.bal < peak.bal && e.cmd != peak.cmd &&
                    isQuorum(q) ==> exists (a: Replica) :: a in q && e.bal < a.bal && !acked(a, next, e.bal);
                invariant forall (b: machine) :: !acked(b, next, mine);
                invariant forall (q: set[machine]) :: isQuorum(q) ==> exists (a: Replica) :: a in q && a in promised;
                invariant forall new (e: event) :: e is eAccept;
                invariant forall new (e: eAccept) :: e.bal == mine && e.slot == next && e.cmd == proposed[next] && e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in replicas();
            {
                send r, eAccept, (bal = mine, slot = next, cmd = proposed[next], from = this);
            }
            next = next + 1;
            send this, ePropose;
        }
        on eAcceptReply do (m: (bal: int, slot: int, from: Replica)) { // HandleAcceptReplies
            var r: machine;
            if (m.bal != mine) {
                return;
            }
            if (!(m.slot in acks)) {
                acks[m.slot] = default(set[machine]);
            }
            acks[m.slot] += (m.from);
            if (isQuorum(acks[m.slot]) && !(m.slot in chosen)) {
                chosen += (m.slot);
                foreach (r in replicas())
                    invariant forall new (e: event) :: e is eCommitNotice;
                    invariant forall new (e: eCommitNotice) :: e.bal == mine && e.slot == m.slot &&
                        e.cmd == proposed[m.slot] && e.voters == acks[m.slot];
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in replicas();
                {
                    send r, eCommitNotice, (bal = mine, slot = m.slot, cmd = proposed[m.slot], voters = acks[m.slot]);
                }
            }
        }
        on ePrepare do (m: (bal: int, from: Replica)) {
            Promise(m.bal, m.from);
            StepDown();
        }
        on eAccept do (m: (bal: int, slot: int, cmd: Client, from: Replica)) {
            Vote(m);
            StepDown();
        }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) { Commit(m.slot, m.cmd); }
        on eApply do { Apply(); }
        on eRequest do (m: (cmd: Client)) {
            Request(m.cmd);
            send this, ePropose;
        }
        ignore ePrepareReply;
    }

    fun Promise(b: int, from: Replica) { // HandlePrepare
        if (bal < b) {
            bal = b;
            send from, ePrepareReply, (bal = b, votes = votes, from = this);
        }
    }
    fun Vote(m: (bal: int, slot: int, cmd: Client, from: Replica)) { // HandleAccept
        if (bal <= m.bal) {
            bal = m.bal;
            votes[m.slot] = (bal = m.bal, cmd = m.cmd);
            send m.from, eAcceptReply, (bal = m.bal, slot = m.slot, from = this);
        }
    }
    fun StepDown() {
        if (mine < bal) {
            send this, eTimeout;
            goto Following;
        }
    }
    fun Commit(slot: int, cmd: Client) { // HandleCommitNotice
        log[slot] = cmd;
        send this, eApply;
    }
    fun Apply() {
        var c: Client;
        if (!(applied + 1 in log)) {
            return;
        }
        applied = applied + 1;
        c = log[applied];
        if (c != default(Client) && !(c in done)) { // it never is null, which the proof isn't told
            done += (c);
            pending -= (c);
            todo -= (c);
            send c, eReply, (slot = applied, value = value);
            if (isWrite(c)) {
                value = c;
            }
        }
        send this, eApply;
    }
    fun Request(c: Client) {
        if (!(c in done)) {
            pending += (c);
            todo += (c);
        }
    }
}
init-condition forall (r: Replica) :: r.bal == 0 && r.mine == 0 && r.votes == default(map[int, tVote]) &&
    r.log == default(map[int, Client]) && r.promised == default(set[machine]) && r.proposed == default(map[int, Client]) &&
    r.acks == default(map[int, set[machine]]);

pure acked(a: machine, slot: int, bal: int): bool =
    exists (x: eAcceptReply) :: sent x && x.from == a && x.slot == slot && x.bal == bal;

Lemma system {
    invariant all_replicas: forall (m: machine) :: m in replicas() == m is Replica;
    invariant quorum_of: forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Replica;
    invariant quorums_meet: forall (q: set[machine], p: set[machine]) :: isQuorum(q) && isQuorum(p) ==>
        exists (a: Replica) :: a in q && a in p;
}
// Who sends what to whom. Only a ballot's owner prepares it and proposes in it, and it never goes back to an old one
Lemma routing {
    invariant to_replica: forall (e: event, m: machine) :: sent e && e targets m && (e is ePrepare || e is ePrepareReply ||
        e is eAccept || e is eAcceptReply || e is eCommitNotice) ==> m is Replica;
    invariant owns: forall (r: Replica) :: 0 <= r.mine && 0 <= r.bal && (0 < r.mine ==> owner(r.mine) == r);
    invariant standing: forall (r: Replica) :: r is Preparing || r is Leading ==> 0 < r.mine;
    invariant prepare: forall (e: ePrepare) :: sent e ==> e.from is Replica && e.from == owner(e.bal) && 0 < e.bal && e.bal <= e.from.mine;
    invariant accept: forall (e: eAccept) :: sent e ==> e.from is Replica && e.from == owner(e.bal) && 0 < e.bal && e.bal <= e.from.mine;
    invariant promise: forall (e: ePrepareReply, r: Replica) :: sent e ==> e.from is Replica && 0 < e.bal && e.bal <= e.from.bal &&
        (e targets r ==> r == owner(e.bal) && e.bal <= r.mine);
    invariant ack: forall (e: eAcceptReply, r: Replica) :: sent e ==> e.from is Replica && 0 < e.bal && e.bal <= e.from.bal &&
        (e targets r ==> r == owner(e.bal) && e.bal <= r.mine);
}
// A ballot has one proposal per slot: what its leader noted in proposed
Lemma proposals {
    invariant noted: forall (e: eAccept, r: Replica) :: sent e && e.from == r && e.bal == r.mine ==>
        !(r is Preparing) && e.slot in r.proposed && r.proposed[e.slot] == e.cmd;
    invariant filled: forall (r: Replica, s: int) :: s in r.proposed ==> s < r.next;
    invariant one: forall (e: eAccept, f: eAccept) :: sent e && sent f && e.bal == f.bal && e.slot == f.slot ==> e.cmd == f.cmd;
}
// A vote is for a proposal; a replica's last vote in a slot is its highest, and a promise reports it
Lemma voting {
    invariant voted: forall (r: Replica, s: int) :: s in r.votes ==> 0 < r.votes[s].bal && r.votes[s].bal <= r.bal &&
        exists (e: eAccept) :: sent e && e.bal == r.votes[s].bal && e.slot == s && e.cmd == r.votes[s].cmd;
    invariant acked: forall (x: eAcceptReply) :: sent x ==> x.slot in x.from.votes && x.bal <= x.from.votes[x.slot].bal &&
        exists (e: eAccept) :: sent e && e.bal == x.bal && e.slot == x.slot;
    invariant reported: forall (p: ePrepareReply, s: int) :: sent p && s in p.votes ==> 0 < p.votes[s].bal && p.votes[s].bal < p.bal &&
        exists (e: eAccept) :: sent e && e.bal == p.votes[s].bal && e.slot == s && e.cmd == p.votes[s].cmd;
    invariant reported_all: forall (p: ePrepareReply, x: eAcceptReply) :: sent p && sent x && p.from == x.from && x.bal < p.bal ==>
        x.slot in p.votes && x.bal <= p.votes[x.slot].bal;
}
// What a leader holds is what its quorum sent it
Lemma leading {
    invariant promises: forall (r: Replica, a: machine) :: a in r.promised ==> a is Replica && a in r.replies &&
        exists (p: ePrepareReply) :: sent p && p.from == a && p.bal == r.mine && p.votes == r.replies[a];
    invariant past: forall (r: Replica, a: Replica) :: a in r.promised ==> r.mine <= a.bal;
    invariant heard: forall (r: Replica, a: machine, x: eAcceptReply) :: a in r.promised && sent x && x.from == a && x.bal < r.mine ==>
        x.slot in r.replies[a] && x.bal <= r.replies[a][x.slot].bal;
    invariant held: forall (r: Replica, a: machine, s: int) :: a in r.promised && s in r.replies[a] ==>
        0 < r.replies[a][s].bal && r.replies[a][s].bal < r.mine &&
        exists (e: eAccept) :: sent e && e.bal == r.replies[a][s].bal && e.slot == s && e.cmd == r.replies[a][s].cmd;
    invariant quorum: forall (r: Replica) :: r is Leading ==> isQuorum(r.promised);
    invariant acks: forall (r: Replica, s: int, a: machine) :: s in r.acks && a in r.acks[s] ==>
        exists (x: eAcceptReply) :: sent x && x.from == a && x.bal == r.mine && x.slot == s;
}
// Once another command is proposed above it, a proposal can't win: each quorum has a replica past its ballot that didn't
// vote for it
Lemma safe_to_propose {
    invariant prepared: forall (f: eAccept, q: set[machine]) :: sent f && isQuorum(q) ==> exists (a: Replica) :: a in q && f.bal <= a.bal;
    invariant choosable: forall (e: eAccept, f: eAccept, q: set[machine]) :: sent e && sent f && e.slot == f.slot &&
        e.bal < f.bal && e.cmd != f.cmd && isQuorum(q) ==> exists (a: Replica) :: a in q && e.bal < a.bal && !acked(a, e.slot, e.bal);
}
Lemma committed {
    invariant notice: forall (n: eCommitNotice) :: sent n ==> isQuorum(n.voters) &&
        exists (e: eAccept) :: sent e && e.bal == n.bal && e.slot == n.slot && e.cmd == n.cmd;
    invariant voters: forall (n: eCommitNotice, a: machine) :: sent n && a in n.voters ==>
        exists (x: eAcceptReply) :: sent x && x.from == a && x.bal == n.bal && x.slot == n.slot;
    invariant no_other: forall (n: eCommitNotice, f: eAccept) :: sent n && sent f && n.slot == f.slot && n.bal <= f.bal ==>
        f.cmd == n.cmd;
    invariant logged: forall (r: Replica, s: int) :: s in r.log ==>
        exists (n: eCommitNotice) :: sent n && n.slot == s && n.cmd == r.log[s];
}
// The replicated log: no two replicas, at any time, commit different commands in a slot
Theorem Agreement {
    invariant one_commit: forall (n: eCommitNotice, o: eCommitNotice) :: sent n && sent o && n.slot == o.slot ==> n.cmd == o.cmd;
    invariant one_log: forall (r: Replica, t: Replica, s: int) :: s in r.log && s in t.log ==> r.log[s] == t.log[s];
}

// MultiPaxos_MC.cfg: INVARIANTS TypeOK Linearizability for 3 replicas, 2 writes, a read and 2 ballots; here any. Not
// proved: Linearizability, which is about the order of requests and answers; it follows from one log applied in order,
// Agreement, and PTst/MultiPaxos.p checks it. CHECK_DEADLOCK TRUE, that all commands end, is a monitor there.
Proof MultiPaxos_MC_cfg {
    prove system;
    prove routing using system;
    prove proposals using system, routing;
    prove voting using system, routing;
    prove leading using system, routing, voting;
    prove safe_to_propose using system, routing, proposals, voting, leading;
    prove committed using system, routing, proposals, voting, leading, safe_to_propose;
    prove Agreement using system, routing, committed;
}
// MultiPaxos_MC_small.cfg: not translated: the same with a write less, a case of the proof above.
