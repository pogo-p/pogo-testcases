// Paxos.tla as P: single-decree Paxos, the protocol FastPaxos.p speeds up. A Proposer machine runs one ballot
// (PaxosPrepare and PaxosAccept, whose "no 2a for b yet" is its state), an Acceptor holds a replica's maxBallot,
// maxVBallot and maxValue, and a Learner counts phase 2b votes until it decides (PaxosDecide). P differs: TLA has one
// decision variable, set again by any later PaxosDecide; here each learner decides once, and they agree. TLA's messages
// stay readable for ever, P's are delivered once. Any number of each, any ballots from 1, any quorums that meet.

event ePhase1a: (bal: int, from: Proposer);
event ePhase1b: (bal: int, votedBal: int, votedVal: int, acc: Acceptor);
event ePhase2a: (bal: int, val: int);
event ePhase2b: (bal: int, val: int, acc: Acceptor);
event eLearned: (val: int); // told to specs

pure acceptors(): set[machine];
pure learners(): set[machine];
pure ballot(p: Proposer): int;
pure wants(p: Proposer): int; // the value it proposes when free to
pure isQuorum(q: set[machine]): bool;
init-condition forall (m: machine) :: m in acceptors() == m is Acceptor;
init-condition forall (m: machine) :: m in learners() == m is Learner;
init-condition forall (p: Proposer) :: 1 <= ballot(p);
init-condition forall (p: Proposer, r: Proposer) :: ballot(p) == ballot(r) ==> p == r;
init-condition forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Acceptor;
init-condition forall (q: set[machine], r: set[machine]) :: isQuorum(q) && isQuorum(r) ==>
    exists (a: Acceptor) :: a in q && a in r;
init-condition isQuorum(acceptors()); // for progress

machine Proposer {
    var promised: set[machine];
    var high: int; // the highest ballot a promise reported a vote in, 0 for none
    var val: int;  // that vote's value, then the one proposed

    start state Start {
        entry {
            var a: machine;
            foreach (a in acceptors())
                invariant forall new (e: event) :: e is ePhase1a;
                invariant forall new (e: ePhase1a) :: e.bal == ballot(this) && e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
            {
                send a, ePhase1a, (bal = ballot(this), from = this);
            }
            goto Preparing;
        }
    }
    state Preparing {
        on ePhase1b do (m: (bal: int, votedBal: int, votedVal: int, acc: Acceptor)) {
            promised += (m.acc);
            if (m.votedBal > high) {
                high = m.votedBal;
                val = m.votedVal;
            }
            if (isQuorum(promised)) {
                if (high == 0) {
                    val = wants(this);
                }
                Propose();
                goto Proposed;
            }
        }
    }
    state Proposed { ignore ePhase1b; }

    fun Propose() {
        var a: machine;
        foreach (a in acceptors())
            invariant forall new (e: event) :: e is ePhase2a;
            invariant forall new (e: ePhase2a) :: e.bal == ballot(this) && e.val == val;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
        {
            send a, ePhase2a, (bal = ballot(this), val = val);
        }
    }
}
init-condition forall (p: Proposer) :: p.high == 0 && p.promised == default(set[machine]);

machine Acceptor {
    var promised: int; // maxBal
    var bal: int;      // maxVBal
    var val: int;      // maxVal

    start state Voting {
        on ePhase1a do (m: (bal: int, from: Proposer)) {
            if (promised < m.bal) {
                promised = m.bal;
                send m.from, ePhase1b, (bal = m.bal, votedBal = bal, votedVal = val, acc = this);
            }
        }
        on ePhase2a do (m: (bal: int, val: int)) {
            var l: machine;
            if (promised <= m.bal) {
                promised = m.bal;
                bal = m.bal;
                val = m.val;
                foreach (l in learners())
                    invariant forall new (e: event) :: e is ePhase2b;
                    invariant forall new (e: ePhase2b) :: e.bal == bal && e.val == val && e.acc == this;
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in learners();
                {
                    send l, ePhase2b, (bal = bal, val = val, acc = this);
                }
            }
        }
    }
}
init-condition forall (a: Acceptor) :: a.promised == 0 && a.bal == 0 && a.val == 0;

machine Learner {
    var votes: map[int, set[machine]]; // who voted in each ballot
    var bal: int;                      // the ballot it learned from, its value and quorum
    var val: int;
    var quorum: set[machine];

    start state Learning {
        on ePhase2b do (m: (bal: int, val: int, acc: Acceptor)) {
            if (!(m.bal in votes)) {
                votes[m.bal] = default(set[machine]);
            }
            votes[m.bal] += (m.acc);
            if (isQuorum(votes[m.bal])) {
                bal = m.bal;
                val = m.val;
                quorum = votes[m.bal];
                announce eLearned, (val = val,);
                goto Learned;
            }
        }
    }
    state Learned { ignore ePhase2b; }
}
init-condition forall (n: Learner) :: n.votes == default(map[int, set[machine]]);

Lemma system {
    invariant all_acceptors: forall (m: machine) :: m in acceptors() == m is Acceptor;
    invariant all_learners: forall (m: machine) :: m in learners() == m is Learner;
    invariant ballots: forall (p: Proposer) :: 1 <= ballot(p);
    invariant one_proposer: forall (p: Proposer, r: Proposer) :: ballot(p) == ballot(r) ==> p == r;
    invariant quorum_of: forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Acceptor;
    invariant quorums_meet: forall (q: set[machine], r: set[machine]) :: isQuorum(q) && isQuorum(r) ==>
        exists (a: Acceptor) :: a in q && a in r;
}
// Who each message goes to, and what it says of its sender. A 2a is its ballot's proposer's: OneValuePerBallot
Lemma routing {
    invariant phase1a: forall (e: ePhase1a, m: machine) :: sent e ==> e.from is Proposer && e.bal == ballot(e.from) &&
        !(e.from is Start) && (e targets m ==> m is Acceptor);
    invariant phase1b: forall (e: ePhase1b, m: machine) :: sent e && e targets m ==> m is Proposer;
    invariant phase1b_of: forall (e: ePhase1b, p: Proposer) :: sent e && e targets p ==>
        e.bal == ballot(p) && e.acc is Acceptor && !(p is Start);
    invariant phase2a: forall (e: ePhase2a, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant phase2a_of: forall (e: ePhase2a) :: sent e ==>
        exists (p: Proposer) :: p is Proposed && ballot(p) == e.bal && p.val == e.val;
    invariant phase2b: forall (e: ePhase2b, m: machine) :: sent e ==> e.acc is Acceptor && (e targets m ==> m is Learner);
    invariant phase2b_of: forall (e: ePhase2b) :: sent e ==>
        exists (p: Proposer) :: p is Proposed && ballot(p) == e.bal && p.val == e.val;
}
// An acceptor's bal is the highest ballot it voted in, at most what it promised; a promise reports it
Lemma acceptance {
    invariant below_promised: forall (a: Acceptor) :: a.bal <= a.promised && 0 <= a.bal;
    invariant voted: forall (e: ePhase2b) :: sent e ==> 0 < e.bal && e.bal <= e.acc.bal;
    invariant vote_proposed: forall (a: Acceptor) :: 0 < a.bal ==>
        exists (p: Proposer) :: p is Proposed && ballot(p) == a.bal && p.val == a.val;
    invariant promise: forall (e: ePhase1b) :: sent e ==>
        e.bal <= e.acc.promised && e.votedBal < e.bal && 0 <= e.votedBal;
    invariant promise_proposed: forall (e: ePhase1b) :: sent e && 0 < e.votedBal ==>
        exists (p: Proposer) :: p is Proposed && ballot(p) == e.votedBal && p.val == e.votedVal;
    invariant promise_highest: forall (e: ePhase1b, x: ePhase2b) :: sent e && sent x && x.acc == e.acc && x.bal < e.bal ==>
        x.bal <= e.votedBal;
}
// What a proposer knows of its quorum: every vote below its ballot is at most high, and high's proposer has its value
Lemma proposing {
    invariant fresh: forall (p: Proposer, a: machine) :: p is Start ==> !(a in p.promised) && p.high == 0;
    invariant promised_are: forall (p: Proposer, a: machine) :: a in p.promised ==> a is Acceptor;
    invariant promised_by: forall (p: Proposer, a: Acceptor) :: a in p.promised ==> ballot(p) <= a.promised;
    invariant heard: forall (p: Proposer, a: Acceptor, x: ePhase2b) :: a in p.promised && sent x && x.acc == a &&
        x.bal < ballot(p) ==> x.bal <= p.high;
    invariant high_below: forall (p: Proposer) :: p.high < ballot(p) && 0 <= p.high;
    invariant high_proposed: forall (p: Proposer) :: 0 < p.high ==>
        exists (r: Proposer) :: r is Proposed && ballot(r) == p.high && r.val == p.val;
    invariant quorum_promised: forall (p: Proposer) :: p is Proposed ==> isQuorum(p.promised);
}
// What a learner counted are votes sent; it learned what its ballot's proposer proposed
Lemma learning {
    invariant counted: forall (n: Learner, b: int, a: machine) :: b in n.votes && a in n.votes[b] ==>
        exists (x: ePhase2b) :: sent x && x.acc == a && x.bal == b;
    invariant quorum_voted: forall (n: Learner, a: machine) :: n is Learned && a in n.quorum ==>
        exists (x: ePhase2b) :: sent x && x.acc == a && x.bal == n.bal;
    invariant learned_quorum: forall (n: Learner) :: n is Learned ==> isQuorum(n.quorum);
    invariant learned_value: forall (n: Learner) :: n is Learned ==>
        exists (p: Proposer) :: p is Proposed && ballot(p) == n.bal && p.val == n.val;
}
// VotesSafe: between a proposal and any lower ballot b lies a proposal of the same value whose quorum voted for nothing
// from its high to its own ballot, and b is in between: no other value can be chosen at b
Lemma votes_safe {
    invariant safe_at: forall (p: Proposer, r: Proposer) :: p is Proposed && ballot(r) < ballot(p) ==>
        exists (j: Proposer) :: j is Proposed && j.val == p.val && j.high <= ballot(r) && ballot(r) < ballot(j);
}
Lemma seen {
    invariant learned_seen: forall (p: Proposer, n: Learner) :: p is Proposed && n is Learned && n.bal < ballot(p) ==>
        n.bal <= p.high;
}
Theorem Agreement {
    invariant later_same: forall (p: Proposer, n: Learner) :: p is Proposed && n is Learned && n.bal <= ballot(p) ==>
        p.val == n.val;
    invariant one_value: forall (n: Learner, o: Learner) :: n is Learned && o is Learned ==> n.val == o.val;
}

// PaxosNontriviality: what is decided was proposed (learned_value above), and a promise reports a value only with a vote
Theorem Nontriviality {
    invariant reports_vote: forall (e: ePhase1b) :: sent e && e.votedBal == 0 ==> e.votedVal == 0;
    invariant no_vote: forall (a: Acceptor) :: a.bal == 0 ==> a.val == 0;
}

// Paxos.cfg: INVARIANTS PaxosTypeOK PaxosNontriviality, PROPERTY PaxosConsistency (a decision never changes: Agreement),
// for 4 replicas, 3 values and ballots 0..2; here any.
Proof Paxos_cfg {
    prove system;
    prove routing using system;
    prove acceptance using system, routing;
    prove proposing using system, routing, acceptance;
    prove learning using system, routing;
    prove votes_safe using system, routing, proposing;
    prove seen using system, routing, proposing, learning;
    prove Agreement using system, routing, proposing, learning, votes_safe, seen;
    prove Nontriviality using system, routing, acceptance;
}
