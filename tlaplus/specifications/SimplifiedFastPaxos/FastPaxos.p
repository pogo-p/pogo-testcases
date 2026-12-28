// FastPaxos.tla as P: Lamport's Fast Paxos, simplified upstream to one coordinator and no phase 1. In a fast ballot the
// Coordinator sends eAny and each Acceptor votes for the first value a Client sends it; votes of a fast quorum for one
// value decide it. Votes may collide: the coordinator then runs a classic ballot for a value no other can still beat.
// TLA picks that value by IsMajorityValue over a fast quorum's votes. Here the coordinator keeps, per value, who voted
// against it, and rules the value out once those meet every fast quorum: the same test, as a fast quorum's majority is
// more than the N - F acceptors a fast quorum leaves out. TLA's cValue, one value for every classic ballot, is val.
// P differs: an acceptor votes in the newest fast ballot it heard of, not in any; the coordinator needs no collision to
// go classic. Any number of values, clients, acceptors, learners and ballots.

event eAny: (bal: int);                                             // TLA's 2a with value any
event ePropose: (val: int);
event eAccept: (bal: int, val: int);                                // 2a of a classic ballot
event eVote: (bal: int, val: int, fast: bool, acc: Acceptor);       // 2b
event eNext;                                                        // the coordinator's own: try another ballot
event eLearned: (val: int);                                         // told to specs

pure coordinator(): Coordinator;
pure acceptors(): set[machine];
pure learners(): set[machine];
pure wants(c: Client): int;
pure fastSize(): int; // F: the size of a fast quorum
pure isQuorum(q: set[machine]): bool; // of a classic ballot
pure isFast(q: set[machine]): bool;
pure meetsFast(s: set[machine]): bool; // s is more than a fast quorum leaves out, so it meets each
init-condition forall (c: machine) :: c == coordinator() == c is Coordinator;
init-condition forall (m: machine) :: m in acceptors() == m is Acceptor;
init-condition forall (m: machine) :: m in learners() == m is Learner;
init-condition fastSize() <= sizeof(acceptors()) && 4 * fastSize() >= 3 * sizeof(acceptors()); // FastAssume
init-condition forall (q: set[machine]) :: isQuorum(q) == (2 * sizeof(q) > sizeof(acceptors()));
init-condition forall (q: set[machine]) :: isFast(q) == (sizeof(q) >= fastSize() && forall (m: machine) :: m in q ==> m is Acceptor);
init-condition forall (s: set[machine]) :: meetsFast(s) ==
    (sizeof(s) > sizeof(acceptors()) - fastSize() && forall (m: machine) :: m in s ==> m is Acceptor);
// what those sizes give, which the solver can't count out
init-condition forall (s: set[machine], q: set[machine]) :: isFast(q) && (isFast(s) || meetsFast(s)) ==>
    exists (a: Acceptor) :: a in s && a in q;

machine Client {
    start state Proposing {
        entry {
            var a: machine;
            foreach (a in acceptors())
                invariant forall new (e: event) :: e is ePropose;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
            {
                send a, ePropose, (val = wants(this),);
            }
        }
    }
}

machine Coordinator {
    var bal: int;
    var voters: set[machine];
    var seen: set[int];                   // the values voted for
    var against: map[int, set[machine]];  // per value seen, who voted for another
    var open: set[int];                   // the values seen and not ruled out
    var val: int;                         // the classic ballots' value

    start state Start {
        entry {
            OpenFast();
            send this, eNext;
            goto Fast;
        }
    }
    state Fast {
        on eVote do (m: (bal: int, val: int, fast: bool, acc: Acceptor)) {
            var v: int;
            var rest: set[int];
            Count(m.val, m.acc);
            v = m.val;
            if (sizeof(open) > 0) {
                v = choose(open);
            }
            rest = open;
            rest -= (v);
            if (rest == default(set[int]) && meetsFast(voters)) { // no value but v, seen or not, can still be chosen
                val = v;
                RunClassic();
                goto Classic;
            }
        }
        on eNext do {
            if ($) {
                OpenFast();
                send this, eNext;
            }
        }
    }
    state Classic {
        ignore eVote;
        on eNext do {
            if ($) {
                OpenFast();
                send this, eNext;
            } else if ($) {
                RunClassic();
                send this, eNext;
            }
        }
    }

    fun Count(v: int, acc: Acceptor) {
        var w: int;
        if (!(v in seen)) {
            seen += (v);
            open += (v);
            against[v] = voters;
        }
        voters += (acc);
        foreach (w in seen)
            invariant forall (u: int) :: u in seen ==> u in against;
            invariant forall (u: int) :: u in seen && !(u in open) ==> meetsFast(against[u]);
            invariant forall (u: int) :: u in open ==> u in seen;
            invariant forall (u: int, a: Acceptor) :: u in seen && a in against[u] ==> a is Voted && a.val != u;
            invariant forall (u: int, m: machine) :: u in seen && m in against[u] ==> m is Acceptor;
        {
            if (w in open) { // a value once ruled out stays so
                if (w != v) {
                    against[w] += (acc);
                }
                if (meetsFast(against[w])) {
                    open -= (w);
                }
            }
        }
    }
    fun OpenFast() {
        var a: machine;
        bal = bal + 1;
        foreach (a in acceptors())
            invariant forall new (e: event) :: e is eAny;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
        {
            send a, eAny, (bal = bal,);
        }
    }
    fun RunClassic() {
        var a: machine;
        bal = bal + 1;
        foreach (a in acceptors())
            invariant forall new (e: event) :: e is eAccept;
            invariant forall new (e: eAccept) :: e.val == val;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
        {
            send a, eAccept, (bal = bal, val = val);
        }
    }
}
init-condition forall (c: Coordinator) :: c.voters == default(set[machine]) && c.seen == default(set[int]) &&
    c.open == default(set[int]);

machine Acceptor {
    var bal: int; // the ballot it is open to or voted in
    var val: int; // what it voted for: it votes for nothing else but a classic ballot's value

    start state Idle {
        defer ePropose;
        on eAny do (m: (bal: int)) {
            bal = m.bal;
            goto Open;
        }
        on eAccept do (m: (bal: int, val: int)) { Accept(m.bal, m.val); }
    }
    state Open {
        on ePropose do (m: (val: int)) {
            val = m.val;
            Vote(true);
            goto Voted;
        }
        on eAny do (m: (bal: int)) {
            if (bal < m.bal) {
                bal = m.bal;
            }
        }
        on eAccept do (m: (bal: int, val: int)) { Accept(m.bal, m.val); }
    }
    state Voted {
        ignore ePropose;
        on eAny do (m: (bal: int)) {
            if (bal < m.bal) {
                bal = m.bal;
                Vote(true);
            }
        }
        on eAccept do (m: (bal: int, val: int)) { Accept(m.bal, m.val); }
    }

    fun Accept(b: int, v: int) {
        if (bal < b) {
            bal = b;
            val = v;
            Vote(false);
            goto Voted;
        }
    }
    fun Vote(fast: bool) {
        var l: machine;
        send coordinator(), eVote, (bal = bal, val = val, fast = fast, acc = this);
        foreach (l in learners())
            invariant forall new (e: event) :: e is eVote;
            invariant forall new (e: eVote) :: e.val == val && e.fast == fast && e.acc == this;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in learners() || m == coordinator();
        {
            send l, eVote, (bal = bal, val = val, fast = fast, acc = this);
        }
    }
}

machine Learner {
    var votes: map[(bal: int, val: int, fast: bool), set[machine]];
    var val: int;
    var fast: bool;
    var quorum: set[machine];

    start state Learning {
        on eVote do (m: (bal: int, val: int, fast: bool, acc: Acceptor)) {
            var k: (bal: int, val: int, fast: bool);
            k = (bal = m.bal, val = m.val, fast = m.fast);
            if (!(k in votes)) {
                votes[k] = default(set[machine]);
            }
            votes[k] += (m.acc);
            if ((m.fast && isFast(votes[k])) || (!m.fast && isQuorum(votes[k]))) { // FastDecide, ClassicDecide
                val = m.val;
                fast = m.fast;
                quorum = votes[k];
                announce eLearned, (val = val,);
                goto Learned;
            }
        }
    }
    state Learned { ignore eVote; }
}
init-condition forall (n: Learner) :: n.votes == default(map[(bal: int, val: int, fast: bool), set[machine]]);

// who voted, by the coordinator's count, for another value than w
pure votedAgainst(c: Coordinator, w: int, a: machine): bool = (w in c.seen && a in c.against[w]) || (!(w in c.seen) && a in c.voters);

Lemma system {
    invariant one_coordinator: forall (c: machine) :: c == coordinator() == c is Coordinator;
    invariant all_acceptors: forall (m: machine) :: m in acceptors() == m is Acceptor;
    invariant all_learners: forall (m: machine) :: m in learners() == m is Learner;
    invariant fast_meet: forall (s: set[machine], q: set[machine]) :: isFast(q) && (isFast(s) || meetsFast(s)) ==> exists (a: Acceptor) :: a in s && a in q;
}
// Who each message goes to; a classic ballot's messages carry the coordinator's value
Lemma routing {
    invariant to_acceptor: forall (e: event, m: machine) :: sent e && e targets m && (e is eAny || e is ePropose || e is eAccept) ==>
        m is Acceptor;
    invariant next_to: forall (e: eNext, m: machine) :: sent e && e targets m ==> m is Coordinator && !(m is Start);
    invariant vote_to: forall (e: eVote, m: machine) :: sent e && e targets m ==> m is Coordinator || m is Learner;
    invariant classic: forall (e: eAccept, c: Coordinator) :: sent e ==> c is Classic && e.val == c.val;
    invariant vote: forall (e: eVote) :: sent e ==> e.acc is Acceptor && e.acc is Voted;
    invariant classic_vote: forall (e: eVote, c: Coordinator) :: sent e && !e.fast ==> c is Classic && e.val == c.val;
}
// Until the coordinator goes classic, an acceptor has voted for one value only
Lemma sticky {
    invariant one_vote: forall (e: eVote, a: Acceptor, c: Coordinator) :: sent e && e.acc == a && !(c is Classic) ==> e.val == a.val;
}
// What the coordinator counted: who voted against a value, enough of them when it is ruled out
Lemma counting {
    invariant voters: forall (c: Coordinator, a: machine) :: a in c.voters ==> a is Acceptor && a is Voted;
    invariant against: forall (c: Coordinator, w: int, a: machine) :: w in c.seen && a in c.against[w] ==> a is Acceptor && a is Voted;
    invariant counted: forall (c: Coordinator, w: int, a: Acceptor) :: !(c is Classic) && votedAgainst(c, w, a) ==> a.val != w;
    invariant open_seen: forall (c: Coordinator, w: int) :: w in c.open ==> w in c.seen;
    invariant seen: forall (c: Coordinator, w: int) :: w in c.seen ==> w in c.against;
    invariant ruled_out: forall (c: Coordinator, w: int) :: w in c.seen && !(w in c.open) ==> meetsFast(c.against[w]);
}
// Once it goes classic for val, whoever voted against another value w never votes for w
Lemma classic_safe {
    invariant others_out: forall (c: Coordinator, w: int) :: c is Classic && w != c.val ==>
        (w in c.seen && meetsFast(c.against[w])) || (!(w in c.seen) && meetsFast(c.voters));
    invariant never: forall (c: Coordinator, w: int, a: Acceptor) :: c is Classic && w != c.val && votedAgainst(c, w, a) ==>
        a.val != w && forall (x: eVote) :: sent x && x.acc == a ==> x.val != w;
}
// so a fast quorum can't have voted for w
Lemma beaten {
    invariant seen: forall (c: Coordinator, w: int, q: set[machine]) :: c is Classic && w != c.val && w in c.seen &&
        isFast(q) ==> exists (a: Acceptor) :: a in q && a in c.against[w];
    invariant unseen: forall (c: Coordinator, w: int, q: set[machine]) :: c is Classic && w != c.val && !(w in c.seen) &&
        isFast(q) ==> exists (a: Acceptor) :: a in q && a in c.voters;
}
Lemma learning {
    invariant counted: forall (n: Learner, k: (bal: int, val: int, fast: bool), a: machine) :: k in n.votes && a in n.votes[k] ==>
        exists (x: eVote) :: sent x && x.acc == a && x.val == k.val && x.fast == k.fast;
    invariant voters: forall (n: Learner, a: machine) :: n is Learned && a in n.quorum ==>
        a is Acceptor && exists (x: eVote) :: sent x && x.acc == a && x.val == n.val;
    invariant fast_quorum: forall (n: Learner) :: n is Learned && n.fast ==> isFast(n.quorum);
    invariant classic_value: forall (n: Learner, c: Coordinator) :: n is Learned && !n.fast ==> c is Classic && n.val == c.val;
}
// Before it goes classic: a value ruled out was not learned, and what was learned the coordinator will not rule out
Lemma early {
    invariant voters_seen: forall (c: Coordinator, a: Acceptor) :: !(c is Classic) && a in c.voters ==> a.val in c.seen;
    invariant same_vote: forall (c: Coordinator, n: Learner, a: Acceptor) :: !(c is Classic) && n is Learned && a in n.quorum ==>
        a is Voted && a.val == n.val;
    invariant not_out: forall (c: Coordinator, n: Learner, w: int) :: !(c is Classic) && n is Learned && w in c.seen &&
        !(w in c.open) ==> n.val != w;
}
Lemma learned {
    invariant as_classic: forall (n: Learner, c: Coordinator) :: n is Learned && c is Classic ==> n.val == c.val;
    invariant voters_share: forall (n: Learner, o: Learner) :: n is Learned && o is Learned && n.fast && o.fast ==>
        exists (a: Acceptor) :: a in n.quorum && a in o.quorum;
}
Theorem Agreement {
    invariant one_value: forall (n: Learner, o: Learner) :: n is Learned && o is Learned ==> n.val == o.val;
}

// FastPaxos.cfg: INVARIANTS FastTypeOK FastNontriviality (what is learned was voted for: learning's voters), PROPERTY
// PaxosConsistency (a decision never changes: Agreement), for 4 replicas, 3 values and ballots 0..4; here any.
Proof FastPaxos_cfg {
    prove system;
    prove routing using system;
    prove sticky using system, routing;
    prove counting using system, routing, sticky;
    prove classic_safe using system, routing, sticky, counting;
    prove beaten using system, counting, classic_safe;
    prove learning using system, routing;
    prove early using system, routing, sticky, counting, learning;
    prove learned using system, routing, sticky, counting, classic_safe, beaten, learning, early;
    prove Agreement using system, sticky, learning, learned;
}
