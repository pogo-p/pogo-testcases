// PaxosCommit.tla as P: Gray and Lamport's non-blocking commit. Each RM's prepare/abort is one instance of Paxos; the
// transaction commits once every instance chose prepared, and aborts once one chose aborted. A TLA instance shares
// nothing with the others, so an Acceptor machine is one acceptor in one RM's instance (aState[ins][acc]), and a Leader
// is one ballot of it. The first ballot belongs to the RM: it sends its vote to that ballot's leader, which needs no
// phase 1 (TLA: the RM sends phase 2a itself). Any TM may announce the outcome (TLA's Decide, by "any process").
// P differs: phase 2b goes to the leader of its ballot, which tells the TMs what was chosen; TLA's Decide reads the
// 2b messages itself. Ballots count from 1, so that 0 is TLA's -1, no vote yet. Any number of RMs, acceptors, ballots
// and TMs, and any quorums, for TLC's 2, 3, {0, 1} and majorities. PCTypeOK is all upstream checks; Consistency below is TCommit's, which TLA states as PCSpec => TC!TCSpec
// and doesn't prove.

enum tVal { NONE, PREPARED, ABORTED }

event eVote: (val: tVal);                                                  // an RM's, for ballot 1
event ePhase1a: (bal: int, from: Leader);
event ePhase1b: (mbal: int, bal: int, val: tVal, acc: Acceptor);
event ePhase2a: (bal: int, val: tVal, from: Leader);
event ePhase2b: (bal: int, val: tVal, acc: Acceptor);
event eChosen: (rm: RM, val: tVal, from: Leader);
event eCommit;
event eAbort;

pure rms(): set[machine];
pure tms(): set[machine];
pure ins(l: Leader): RM;
pure ballot(l: Leader): int;
pure first(r: RM): Leader;             // the leader of r's ballot 1
pure acceptors(r: RM): set[machine];   // of r's instance
pure isQuorum(r: RM, q: set[machine]): bool;

init-condition forall (m: machine) :: m in rms() == m is RM;
init-condition forall (m: machine) :: m in tms() == m is TM;
init-condition forall (l: Leader) :: ins(l) is RM && 1 <= ballot(l);
init-condition forall (l: Leader, k: Leader) :: ins(l) == ins(k) && ballot(l) == ballot(k) ==> l == k;
init-condition forall (r: RM) :: first(r) is Leader && ins(first(r)) == r && ballot(first(r)) == 1;
init-condition forall (r: RM, a: machine) :: a in acceptors(r) ==> a is Acceptor;
init-condition forall (r: RM, s: RM, a: machine) :: a in acceptors(r) && a in acceptors(s) ==> r == s;
init-condition forall (r: RM, q: set[machine], a: machine) :: isQuorum(r, q) && a in q ==> a in acceptors(r);
init-condition forall (r: RM, p: set[machine], q: set[machine]) :: isQuorum(r, p) && isQuorum(r, q) ==>
    exists (a: Acceptor) :: a in p && a in q;
init-condition forall (r: RM) :: isQuorum(r, acceptors(r)); // for progress

machine RM {
    var vote: tVal;

    start state Working {
        entry {
            vote = ABORTED;             // RMChooseToAbort
            if ($) {
                vote = PREPARED;        // RMPrepare
            }
            send first(this), eVote, (val = vote,);
            if (vote == PREPARED) {
                goto Prepared;
            }
            goto Aborted;
        }
        defer eCommit, eAbort; // the entry comes first
    }
    state Prepared {
        on eCommit goto Committed;
        on eAbort goto Aborted;
    }
    state Committed { ignore eCommit; }
    state Aborted { ignore eAbort; }
}
init-condition forall (r: RM) :: r.vote == NONE;

machine Leader {
    var promised: set[machine];
    var high: int;              // the highest ballot a promise reported a vote in, 0 for none
    var val: tVal;              // that vote's value, then the one proposed
    var accepted: set[machine];

    start state Start {
        entry {
            var a: machine;
            if (ballot(this) == 1) {
                goto Waiting;
            }
            foreach (a in acceptors(ins(this)))
                invariant forall new (e: event) :: e is ePhase1a;
                invariant forall new (e: ePhase1a) :: e.bal == ballot(this) && e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors(ins(this));
            {
                send a, ePhase1a, (bal = ballot(this), from = this);
            }
            goto Preparing;
        }
    }
    state Waiting { // ballot 1, for the RM's vote
        on eVote do (m: (val: tVal)) {
            val = m.val;
            Propose();
        }
    }
    state Preparing {
        on ePhase1b do (m: (mbal: int, bal: int, val: tVal, acc: Acceptor)) {
            promised += (m.acc);
            if (m.bal > high) {
                high = m.bal;
                val = m.val;
            }
            if (isQuorum(ins(this), promised)) {
                if (high == 0) {
                    val = ABORTED;
                }
                Propose();
            }
        }
    }
    state Proposing {
        ignore ePhase1b;
        on ePhase2b do (m: (bal: int, val: tVal, acc: Acceptor)) {
            var t: machine;
            accepted += (m.acc);
            if (isQuorum(ins(this), accepted)) {
                foreach (t in tms())
                    invariant isQuorum(ins(this), accepted);
                    invariant forall new (e: event) :: e is eChosen;
                    invariant forall new (e: eChosen) :: e.rm == ins(this) && e.val == val && e.from == this;
                    invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in tms();
                {
                    send t, eChosen, (rm = ins(this), val = val, from = this);
                }
                goto Chosen;
            }
        }
    }
    state Chosen { ignore ePhase1b, ePhase2b; }

    fun Propose() {
        var a: machine;
        foreach (a in acceptors(ins(this)))
            invariant forall new (e: event) :: e is ePhase2a;
            invariant forall new (e: ePhase2a) :: e.bal == ballot(this) && e.val == val && e.from == this;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors(ins(this));
        {
            send a, ePhase2a, (bal = ballot(this), val = val, from = this);
        }
        goto Proposing;
    }
}
init-condition forall (l: Leader) :: l.high == 0 && l.val == NONE &&
    l.promised == default(set[machine]) && l.accepted == default(set[machine]);

machine Acceptor {
    var mbal: int;
    var bal: int;
    var val: tVal;

    start state Voting {
        on ePhase1a do (m: (bal: int, from: Leader)) {
            if (mbal < m.bal) {
                mbal = m.bal;
                send m.from, ePhase1b, (mbal = m.bal, bal = bal, val = val, acc = this);
            }
        }
        on ePhase2a do (m: (bal: int, val: tVal, from: Leader)) {
            if (mbal <= m.bal) {
                mbal = m.bal;
                bal = m.bal;
                val = m.val;
                send m.from, ePhase2b, (bal = m.bal, val = m.val, acc = this);
            }
        }
    }
}
init-condition forall (a: Acceptor) :: a.mbal == 0 && a.bal == 0 && a.val == NONE;

machine TM {
    var prepared: set[machine]; // the RMs whose instance chose prepared

    start state Deciding {
        on eChosen do (m: (rm: RM, val: tVal, from: Leader)) {
            if (m.val == ABORTED) {
                Announce(eAbort);
                goto Decided;
            }
            prepared += (m.rm);
            if (prepared == rms()) {
                Announce(eCommit);
                goto Decided;
            }
        }
    }
    state Decided { ignore eChosen; }

    fun Announce(outcome: event) {
        var r: machine;
        foreach (r in rms())
            invariant forall new (e: event) :: (e is eCommit && outcome == eCommit) || (e is eAbort && outcome == eAbort);
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in rms();
        {
            send r, outcome;
        }
    }
}
init-condition forall (t: TM) :: t.prepared == default(set[machine]);

// The leader proposed val; then a quorum accepted it, so it is chosen
pure proposed(l: Leader): bool = l is Proposing || l is Chosen;
pure chose(l: Leader): bool = l is Chosen;

Lemma system {
    invariant all_rms: forall (m: machine) :: m in rms() == m is RM;
    invariant all_tms: forall (m: machine) :: m in tms() == m is TM;
    invariant leaders: forall (l: Leader) :: ins(l) is RM && 1 <= ballot(l);
    invariant one_leader: forall (l: Leader, k: Leader) :: ins(l) == ins(k) && ballot(l) == ballot(k) ==> l == k;
    invariant firsts: forall (r: RM) :: first(r) is Leader && ins(first(r)) == r && ballot(first(r)) == 1;
    invariant acceptors_are: forall (r: RM, a: machine) :: a in acceptors(r) ==> a is Acceptor;
    invariant own_acceptors: forall (r: RM, s: RM, a: machine) :: a in acceptors(r) && a in acceptors(s) ==> r == s;
    invariant quorum_of: forall (r: RM, q: set[machine], a: machine) :: isQuorum(r, q) && a in q ==> a in acceptors(r);
    invariant quorums_meet: forall (r: RM, p: set[machine], q: set[machine]) :: isQuorum(r, p) && isQuorum(r, q) ==>
        exists (a: Acceptor) :: a in p && a in q;
}
// Who each message goes to, and what it says of its sender
Lemma routing {
    invariant vote_to: forall (e: eVote, m: machine) :: sent e && e targets m ==> m is Leader;
    invariant vote_of: forall (e: eVote, l: Leader) :: sent e && e targets l ==>
        l == first(ins(l)) && e.val == ins(l).vote && e.val != NONE && !(ins(l) is Working);
    invariant phase1a: forall (e: ePhase1a, m: machine) :: sent e ==> e.from is Leader && e.bal == ballot(e.from) &&
        1 < e.bal && !(e.from is Start) && !(e.from is Waiting) && (e targets m ==> m in acceptors(ins(e.from)));
    invariant phase1b_to: forall (e: ePhase1b, m: machine) :: sent e && e targets m ==> m is Leader;
    invariant phase1b: forall (e: ePhase1b, l: Leader) :: sent e && e targets l ==> e.mbal == ballot(l) && 1 < e.mbal &&
        e.acc in acceptors(ins(l)) && !(l is Start) && !(l is Waiting);
    invariant phase2a: forall (e: ePhase2a, m: machine) :: sent e ==> e.from is Leader && e.bal == ballot(e.from) &&
        e.val == e.from.val && proposed(e.from) && (e targets m ==> m in acceptors(ins(e.from)));
    invariant phase2b_to: forall (e: ePhase2b, m: machine) :: sent e && e targets m ==> m is Leader;
    invariant phase2b: forall (e: ePhase2b, l: Leader) :: sent e && e targets l ==> e.bal == ballot(l) && e.val == l.val &&
        proposed(l) && e.acc in acceptors(ins(l));
    invariant chosen: forall (e: eChosen, m: machine) :: sent e ==> e.from is Leader && e.rm == ins(e.from) &&
        e.val == e.from.val && chose(e.from) && (e targets m ==> m is TM);
    invariant outcome_to: forall (e: event, m: machine) :: sent e && e targets m && (e is eCommit || e is eAbort) ==> m is RM;
}
// The vote reaches the first leader once, while it waits for it
Lemma first_ballot {
    invariant waiting: forall (l: Leader) :: l is Waiting ==> ballot(l) == 1;
    invariant preparing: forall (l: Leader) :: l is Preparing ==> 1 < ballot(l);
    invariant not_voted: forall (r: RM) :: r is Working ==> first(r) is Start || first(r) is Waiting;
    invariant vote_waits: forall (e: eVote, l: Leader) :: inflight e && e targets l ==> l is Start || l is Waiting;
    invariant one_vote: forall (e: eVote, f: eVote, l: Leader) :: sent e && sent f && e targets l && f targets l ==> e == f;
}
// An acceptor's bal is the highest ballot it voted in, below what it promised; a promise reports it
Lemma acceptance {
    invariant below_promised: forall (a: Acceptor) :: a.bal <= a.mbal && 0 <= a.bal;
    invariant voted: forall (e: ePhase2b) :: sent e ==> 0 < e.bal && e.bal <= e.acc.bal;
    invariant vote_proposed: forall (a: Acceptor) :: 0 < a.bal ==>
        exists (l: Leader) :: proposed(l) && ballot(l) == a.bal && l.val == a.val && a in acceptors(ins(l));
    invariant promise: forall (e: ePhase1b) :: sent e ==> e.mbal <= e.acc.mbal && e.bal < e.mbal && 0 <= e.bal;
    invariant promise_proposed: forall (e: ePhase1b) :: sent e && 0 < e.bal ==>
        exists (l: Leader) :: proposed(l) && ballot(l) == e.bal && l.val == e.val && e.acc in acceptors(ins(l));
    invariant promise_highest: forall (e: ePhase1b, x: ePhase2b) :: sent e && sent x && x.acc == e.acc && x.bal < e.mbal ==>
        x.bal <= e.bal;
}
// What a leader knows of its quorum: every vote below its ballot is at most high, and high's leader proposed its value
Lemma leading {
    invariant fresh: forall (l: Leader, a: machine) :: l is Start || l is Waiting ==> !(a in l.promised) && l.high == 0;
    invariant heard: forall (l: Leader, a: Acceptor, x: ePhase2b) :: a in l.promised && sent x && x.acc == a &&
        x.bal < ballot(l) ==> x.bal <= l.high;
    invariant promised_by: forall (l: Leader, a: Acceptor) :: a in l.promised ==> ballot(l) <= a.mbal;
    invariant high_below: forall (l: Leader) :: l.high < ballot(l) && 0 <= l.high;
    invariant high_proposed: forall (l: Leader) :: 0 < l.high ==>
        exists (k: Leader) :: proposed(k) && ins(k) == ins(l) && ballot(k) == l.high && k.val == l.val;
    invariant quorum_promised: forall (l: Leader) :: proposed(l) && 1 < ballot(l) ==> isQuorum(ins(l), l.promised);
    invariant quorum_accepted: forall (l: Leader) :: chose(l) ==> isQuorum(ins(l), l.accepted);
    invariant accepted_by: forall (l: Leader, a: machine) :: a in l.accepted ==>
        exists (x: ePhase2b) :: sent x && x.acc == a && x.bal == ballot(l);
}
// Below any proposal's ballot b lies a leader of the same value whose quorum voted for nothing between its high and
// its own ballot, and b is in between: no other value can be chosen at b
Lemma choosable {
    invariant safe_at: forall (l: Leader, k: Leader) :: proposed(l) && ins(k) == ins(l) && ballot(k) < ballot(l) ==>
        exists (j: Leader) :: proposed(j) && ins(j) == ins(l) && j.val == l.val && j.high <= ballot(k) && ballot(k) < ballot(j);
}
Lemma seen {
    invariant votes_seen: forall (l: Leader, k: Leader) :: proposed(l) && chose(k) && ins(k) == ins(l) &&
        ballot(k) < ballot(l) ==> ballot(k) <= l.high;
    invariant high_value: forall (l: Leader, k: Leader) :: proposed(l) && proposed(k) && ins(k) == ins(l) &&
        ballot(k) == l.high ==> k.val == l.val;
}
// Paxos's agreement, within an instance
Theorem Agreement {
    invariant later_same: forall (l: Leader, k: Leader) :: chose(k) && proposed(l) && ins(k) == ins(l) &&
        ballot(k) < ballot(l) ==> l.val == k.val;
    invariant chosen_same: forall (l: Leader, k: Leader) :: chose(k) && chose(l) && ins(k) == ins(l) ==> l.val == k.val;
}
// Prepared is only proposed for an RM that voted so
Lemma votes {
    invariant real: forall (l: Leader) :: proposed(l) ==> l.val != NONE && (l.val == PREPARED ==> ins(l).vote == PREPARED);
    invariant voted: forall (r: RM) :: r is Working <==> r.vote == NONE;
}
pure allPrepared(): bool = forall (r: RM) :: exists (l: Leader) :: chose(l) && ins(l) == r && l.val == PREPARED;
pure someAborted(): bool = exists (l: Leader) :: chose(l) && l.val == ABORTED;
Lemma outcome {
    invariant counted: forall (t: TM, r: RM) :: r in t.prepared ==> exists (l: Leader) :: chose(l) && ins(l) == r && l.val == PREPARED;
    invariant commit: forall (e: eCommit) :: sent e ==> allPrepared();
    invariant abort: forall (e: eAbort) :: sent e ==> someAborted();
    invariant committed: forall (r: RM) :: r is Committed ==> allPrepared();
    invariant aborted: forall (r: RM) :: r is Aborted ==> r.vote == ABORTED || someAborted();
    invariant not_both: !(allPrepared() && someAborted());
    invariant prepared: forall (r: RM) :: r is Prepared || r is Committed ==> r.vote == PREPARED;
}
Theorem Consistency {
    invariant consistent: forall (r: RM, s: RM) :: !(r is Aborted && s is Committed);
}

// PaxosCommit.cfg: INVARIANT PCTypeOK, which is P's typing, routing, and votes_real; here with Agreement and Consistency.
Proof PaxosCommit_cfg {
    prove system;
    prove routing using system;
    prove first_ballot using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, first_ballot, acceptance;
    prove choosable using system, routing, first_ballot, leading;
    prove seen using system, routing, leading;
    prove Agreement using system, choosable, seen, leading;
    prove votes using system, routing, first_ballot, leading;
    prove outcome using system, routing, Agreement, votes;
    prove Consistency using system, votes, outcome;
}

// PaxosCommit_proof.tla: THEOREM TypeOK_Invariant == PCSpec => []PCTypeOK
Proof PaxosCommit_proof {
    prove system;
    prove routing using system;
    prove first_ballot using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, first_ballot, acceptance;
    prove choosable using system, routing, first_ballot, leading;
    prove seen using system, routing, leading;
    prove Agreement using system, choosable, seen, leading;
    prove votes using system, routing, first_ballot, leading;
    prove outcome using system, routing, Agreement, votes;
    prove Consistency using system, votes, outcome;
}
