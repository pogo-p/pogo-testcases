// MCDistributedReplicatedLog.tla as P: DistributedReplicatedLog.p without what all logs share, which DropCommonPrefix
// leaves out of TLC's states. Every log is a prefix of the longest, so what is left of one is its length past the
// shortest, at most lag(). The states are finite, and check finds InSync's lasso.
// The proof says that a run here is one of TLA's: Logs keeps the whole lengths, which stay as far apart as these, and
// asserts that TLA allows each step, and that a server takes one if it can, as WF asks. TLA's Extend may add several
// values at once, which are several steps here: a run that fails InSync doesn't need that.

event eAct: (s: Server);
event eActed: (s: Server);
event eStep;
event eStart: map[machine, int]; // told to specs, as are:
event eCopy: (s: machine, from: machine, by: int);
event eExtend: (s: machine);
event eApart: map[machine, int];

pure servers(): set[machine];
pure cluster(): Cluster;
pure lag(): int;
init-condition forall (m: machine) :: m in servers() == m is Server;
init-condition cluster() is Cluster && forall (c: Cluster) :: c == cluster();
init-condition 0 <= lag();

machine Cluster {
    var past: map[machine, int]; // the shortest log

    start state Start {
        defer eAct;
        entry {
            var j: machine;
            past = default(map[machine, int]);
            foreach (j in servers())
                invariant forall (k: machine) :: k in past == k in visited && (k in past ==> past[k] == 0);
            {
                past[j] = 0;
            }
            announce eStart, past;
            goto Serving;
        }
    }
    state Serving {
        on eAct do (m: (s: Server)) {
            var j: machine;
            var longer: set[machine];
            var l: int;
            foreach (j in servers())
                invariant forall (k: machine) :: k in longer == (k in visited && past[k] > past[m.s]);
            {
                if (past[j] > past[m.s]) {
                    longer += (j);
                }
            }
            if (longer != default(set[machine])) { // Copy
                j = choose(longer);
                l = past[j] - past[m.s];
                if (l > 1 && $) {
                    l = l - 1;
                }
                announce eCopy, (s = m.s, from = j, by = l);
                past[m.s] = past[m.s] + l;
            } else if (past[m.s] < lag()) { // Extend
                announce eExtend, (s = m.s,);
                past[m.s] = past[m.s] + 1;
            }
            Drop(m.s);
            announce eApart, past;
            send m.s, eActed, (s = m.s,);
        }
    }

    // DropCommonPrefix, from any server's log on
    fun Drop(least: machine) {
        var j: machine;
        var rest: map[machine, int];
        foreach (j in servers())
            invariant least in servers() && forall (k: machine) :: k in visited ==> past[least] <= past[k];
        {
            if (past[j] < past[least]) {
                least = j;
            }
        }
        foreach (j in servers())
            invariant forall (k: machine) :: k in rest == k in visited &&
                (k in rest ==> rest[k] == past[k] - past[least]);
        {
            rest[j] = past[j] - past[least];
        }
        past = rest;
    }
}

machine Server {
    start state Start {
        entry {
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eStep do {
            send cluster(), eAct, (s = this,);
            goto Asking;
        }
    }
    state Asking {
        on eActed do {
            send this, eStep;
            goto Idle;
        }
    }
}

// The whole lengths, as TLA has them
spec Logs observes eStart, eCopy, eExtend, eActed {
    var len: map[machine, int];
    var stepped: bool;
    start state Growing {
        on eStart do (empty: map[machine, int]) {
            len = empty;
            stepped = false;
        }
        on eCopy do (m: (s: machine, from: machine, by: int)) {
            assert m.from in len && len[m.from] > len[m.s], "Copy: from no longer log";
            assert 0 < m.by && len[m.from] - len[m.s] - 1 <= m.by && m.by <= len[m.from] - len[m.s], "Copy: how much";
            len[m.s] = len[m.s] + m.by;
            stepped = true;
        }
        on eExtend do (m: (s: machine)) {
            assert forall (k: machine) :: k in len ==> len[k] <= len[m.s], "Extend: not the longest";
            assert forall (k: machine) :: k in len ==> len[m.s] - len[k] < lag(), "Extend: too far ahead";
            len[m.s] = len[m.s] + 1;
            stepped = true;
        }
        on eActed do (m: (s: Server)) {
            assert stepped || forall (k: machine) :: k in len ==> len[k] <= len[m.s], "Copy left out";
            assert stepped || exists (k: machine) :: k in len && len[m.s] - len[k] >= lag(), "Extend left out";
            stepped = false;
        }
    }
}

Lemma setup {
    invariant servers: forall (m: machine) :: m in servers() == m is Server;
    invariant one_cluster: cluster() is Cluster && forall (c: Cluster) :: c == cluster();
    invariant lag: 0 <= lag();
    invariant asks: forall (e: eAct) :: sent e ==> e.s is Server;
}
// The cluster's logs are as far apart as the whole ones, and one of them is empty: nothing is shared any more
Theorem Same {
    invariant all: forall (c: Cluster, m: machine) :: c is Serving ==>
        m in c.past == m is Server && m in Logs.len == m is Server;
    invariant apart: forall (c: Cluster, i: Server, j: Server) :: c is Serving ==>
        c.past[i] - c.past[j] == Logs.len[i] - Logs.len[j];
    invariant bounded: forall (c: Cluster, i: Server) :: c is Serving ==> 0 <= c.past[i] && c.past[i] <= lag();
    invariant dropped: forall (c: Cluster, i: Server) :: c is Serving ==> exists (j: Server) :: c.past[j] == 0;
    invariant served: forall (c: Cluster) :: c is Serving ==> !Logs.stepped;
}

// MCDistributedReplicatedLog.cfg: InSync fails, which PTst's world finds. TypeOK, BoundedLag and AllExtending are
// DistributedReplicatedLog.p's.
Proof DropCommonPrefix {
    prove setup, Same;
}
