// DistributedReplicatedLog.tla as P: a Server machine per server asks a Cluster machine to Copy or Extend for it, and
// the cluster checks TLA's guards, which read every server's log at once. As each log is a prefix of the longest,
// the cluster keeps that one (master) and each server's length (a server it hasn't counted yet has none); lead is a
// server whose log is master. Copy(i) takes all or all but one of what the longer j has past i; Extend(i), i the
// longest, appends while i is less than lag() ahead of every server. P differs: Extend appends one value a step, as
// TLA's appending s is |s| Extends of one; a Copy of nothing is a stutter, so isn't one.

event eAct: (s: Server);
event eActed;
event eStep;
event eGrew: (s: machine, len: int); // told to specs

pure servers(): set[machine];
pure cluster(): Cluster;
pure lag(): int;
pure nvalues(): int; // values are 1..nvalues()
init-condition forall (m: machine) :: m in servers() == m is Server;
init-condition cluster() is Cluster && forall (c: Cluster) :: c == cluster();
init-condition 0 <= lag() && 1 <= nvalues() && nvalues() <= 100;

machine Cluster {
    var master: seq[int];
    var len: map[machine, int];
    var lead: machine;

    start state Start {
        defer eAct;
        entry {
            master = default(seq[int]);
            len = default(map[machine, int]);
            lead = default(machine);
            goto Serving;
        }
    }
    state Serving {
        on eAct do (m: (s: Server)) {
            var j: machine;
            var seen: set[machine];
            var longer: set[machine];
            var low: int;
            var l: int;
            if (!(m.s in len)) {
                len[m.s] = 0;
            }
            low = len[m.s];
            foreach (j in servers())
                invariant forall (k: machine) :: k in len ==> k is Server && 0 <= len[k] && len[k] <= sizeof(master);
                invariant m.s in len && low <= len[m.s];
                invariant forall (k: machine) :: k in seen ==> k in len && low <= len[k];
                invariant forall (k: machine) :: k in longer ==> k in len && len[k] > len[m.s];
                invariant forall (k: machine) :: k in seen && !(k in longer) ==> len[k] <= len[m.s];
                invariant sizeof(master) > 0 ==> lead in len && len[lead] == sizeof(master);
                invariant forall (a: Server, b: Server) :: a in len && b in len ==> len[a] - len[b] <= lag();
                invariant forall (a: Server, b: Server) :: a in len && !(b in len) ==> len[a] <= lag();
            {
                if (!(j in len)) {
                    len[j] = 0;
                }
                seen += (j);
                if (len[j] > len[m.s]) {
                    longer += (j);
                }
                if (len[j] < low) {
                    low = len[j];
                }
            }
            if (longer != default(set[machine])) { // Copy
                j = choose(longer);
                l = len[j] - len[m.s];
                if (l > 1 && $) {
                    l = l - 1;
                }
                len[m.s] = len[m.s] + l;
                announce eGrew, (s = m.s, len = len[m.s]);
            } else if (seen == servers() && len[m.s] - low < lag()) { // Extend
                master += (sizeof(master), choose(nvalues()) + 1);
                len[m.s] = sizeof(master);
                lead = m.s;
                announce eGrew, (s = m.s, len = len[m.s]);
            }
            send m.s, eActed;
        }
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

Lemma setup {
    invariant servers: forall (m: machine) :: m in servers() == m is Server;
    invariant one_cluster: cluster() is Cluster && forall (c: Cluster) :: c == cluster();
    invariant sizes: 0 <= lag() && 1 <= nvalues() && nvalues() <= 100;
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Cluster;
    invariant acted_to: forall (e: eActed, m: machine) :: sent e && e targets m ==> m is Server;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Server;
}
// A server's one request at a time: its step, its eAct, or the cluster's answer
Lemma turns {
    invariant act: forall (e: eAct) :: inflight e ==> e.s is Asking;
    invariant act_one: forall (e: eAct, f: eAct) :: inflight e && inflight f && e.s == f.s ==> e == f;
    invariant acted: forall (e: eActed, s: Server) :: inflight e && e targets s ==> s is Asking;
    invariant acted_one: forall (e: eActed, f: eActed, s: Server) :: inflight e && inflight f && e targets s &&
        f targets s ==> e == f;
    invariant act_acted: forall (e: eAct, f: eActed) :: inflight e && inflight f ==> !(f targets e.s);
    invariant step: forall (e: eStep, s: Server) :: inflight e && e targets s ==> s is Idle;
    invariant step_one: forall (e: eStep, f: eStep, s: Server) :: inflight e && inflight f && e targets s &&
        f targets s ==> e == f;
}
// The cluster's lengths: of servers, within master, and lead's is master's
Lemma lengths {
    invariant counted: forall (c: Cluster, k: machine) :: !(c is Start) && k in c.len ==> k is Server &&
        0 <= c.len[k] && c.len[k] <= sizeof(c.master);
    invariant lead: forall (c: Cluster) :: !(c is Start) && sizeof(c.master) > 0 ==> c.lead in c.len &&
        c.len[c.lead] == sizeof(c.master);
    invariant entries: forall (c: Cluster, i: int) :: !(c is Start) && 0 <= i && i < sizeof(c.master) ==>
        1 <= c.master[i] && c.master[i] <= nvalues();
}
// BoundedLag: no two logs' lengths differ by more than lag(); one not counted yet is empty
Theorem BoundedLag {
    invariant counted: forall (c: Cluster, i: Server, j: Server) :: !(c is Start) && i in c.len && j in c.len ==>
        c.len[i] - c.len[j] <= lag();
    invariant uncounted: forall (c: Cluster, i: Server, j: Server) :: !(c is Start) && i in c.len &&
        !(j in c.len) ==> c.len[i] <= lag();
}

// MCDistributedReplicatedLog.cfg: INVARIANTS TypeOK and BoundedLag, PROPERTIES AllExtending and InSync, three
// servers, one value, Lag 3; the proof is for any. AllExtending is PTst's.
// MCDistributedReplicatedLog.cfg: not translated: its result is InSync's failure, TLC's lasso in which the logs are
// never all the same again; a proof shows no liveness failure, and random runs keep meeting in sync. TypeOK and
// BoundedLag, which hold, are proved below.
Proof BoundedLagProof {
    prove setup, turns, lengths, BoundedLag;
}
