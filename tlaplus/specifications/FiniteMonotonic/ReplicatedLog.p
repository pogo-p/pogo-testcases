// ReplicatedLog.tla (an append-only log every node executes) as P: the log is a Log machine's, a Node keeps its own
// executed count and asks the log for its next step: WriteTx if it is up to date and has a transaction to write,
// ExecuteTx (the next entry) if it is behind. The log checks TLA's guard against its length. P differs: a node that
// is up to date and has nothing to write waits for the log to grow; each writes writes() transactions,
// WriteFairSpec's "from some point no WriteTx". MCReplicatedLog.cfg's Reduction (dropping the prefix all have
// executed) keeps TLC's space finite: a check needs no such thing.

event eTurn: (n: Node, at: int, tx: int); // n has executed at entries; tx, if not 0, is one for n to write
event eDone: (moved: bool, wrote: bool);  // n executed an entry, its own if wrote
event eStep;
event eLength: (len: int);                // told to specs
event eExecuted: (n: Node, executed: int);

pure log(): Log;
pure ntx(): int;    // transactions are 1..ntx()
pure writes(): int;
init-condition log() is Log && forall (l: Log) :: l == log();
init-condition 1 <= ntx() && ntx() <= 100;

machine Log {
    var entries: seq[int];
    var parked: set[Node]; // up to date with nothing to write, waiting for an entry

    start state Start {
        defer eTurn;
        entry {
            entries = default(seq[int]);
            parked = default(set[Node]);
            goto Serving;
        }
    }
    state Serving {
        on eTurn do (m: (n: Node, at: int, tx: int)) {
            var p: Node;
            var told: set[Node];
            if (m.at < sizeof(entries)) { // ExecuteTx
                send m.n, eDone, (moved = true, wrote = false);
            } else if (m.tx != 0) { // WriteTx
                entries += (sizeof(entries), m.tx);
                announce eLength, (len = sizeof(entries),);
                foreach (p in parked)
                    invariant forall new (e: event) :: e is eDone;
                    invariant forall new (e: eDone) :: !e.moved;
                    invariant forall new (e: eDone) :: forall (q: Node) :: e targets q ==> q in told;
                    invariant forall (q: Node) :: q in told ==> q in parked;
                    invariant forall new (e: eDone) :: forall (q: machine) :: e targets q ==> q is Node;
                    invariant forall new (e: eDone) :: forall (f: eDone, q: Node) :: inflight f && e targets q &&
                        f targets q ==> e == f;
                {
                    if (!(p in told)) { // foreach visits each once; P's proof can't name what it visited
                        told += (p);
                        send p, eDone, (moved = false, wrote = false);
                    }
                }
                parked = default(set[Node]);
                send m.n, eDone, (moved = true, wrote = true);
            } else {
                parked += (m.n);
            }
        }
    }
}

machine Node {
    var executed: int;
    var left: int; // transactions to write

    start state Start {
        entry {
            executed = 0;
            left = writes();
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eStep do {
            var tx: int;
            if (left > 0) {
                tx = choose(ntx()) + 1;
            }
            send log(), eTurn, (n = this, at = executed, tx = tx);
            goto Asking;
        }
    }
    state Asking {
        on eDone do (m: (moved: bool, wrote: bool)) {
            if (m.moved) {
                executed = executed + 1;
                announce eExecuted, (n = this, executed = executed);
            }
            if (m.wrote) {
                left = left - 1;
            }
            send this, eStep;
            goto Idle;
        }
    }
}

Lemma setup {
    invariant one_log: log() is Log && forall (l: Log) :: l == log();
    invariant txs: 1 <= ntx() && ntx() <= 100;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Node;
    invariant turn_to: forall (e: eTurn, m: machine) :: sent e && e targets m ==> m is Log;
    invariant done_to: forall (e: eDone, m: machine) :: sent e && e targets m ==> m is Node;
}
// Before the log starts, nodes have asked at most; then one request per node, its step or the log's answer
Lemma turns {
    invariant boot: forall (e: eDone) :: log() is Start ==> !inflight e;
    invariant boot_parked: forall (l: Log, n: Node) :: !(l is Start) && n in l.parked ==> n is Asking;
    invariant stepping: forall (e: eStep, n: Node) :: inflight e && e targets n ==> n is Idle;
    invariant step_one: forall (e: eStep, f: eStep, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant turn: forall (e: eTurn) :: inflight e ==> e.n is Asking && e.at == e.n.executed &&
        0 <= e.tx && e.tx <= ntx();
    invariant turn_one: forall (e: eTurn, f: eTurn) :: inflight e && inflight f && e.n == f.n ==> e == f;
    invariant done: forall (e: eDone, n: Node) :: inflight e && e targets n ==> n is Asking;
    invariant done_one: forall (e: eDone, f: eDone, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant turn_done: forall (e: eTurn, d: eDone) :: inflight e && inflight d ==> !(d targets e.n);
    invariant turn_parked: forall (e: eTurn) :: inflight e && !(log() is Start) ==> !(e.n in log().parked);
    invariant done_parked: forall (d: eDone, n: Node) :: inflight d && d targets n && !(log() is Start) ==>
        !(n in log().parked);
    invariant parked_real: forall (l: Log) :: !(l is Start) ==> !(default(Node) in l.parked);
}
// Safety: no node has executed past the log's end; what it is told it executed is there; TypeOK: entries are
// transactions, counts naturals
Theorem Safety {
    invariant executed: forall (n: Node) :: !(n is Start) ==> 0 <= n.executed &&
        (!(log() is Start) ==> n.executed <= sizeof(log().entries)) && (log() is Start ==> n.executed == 0);
    invariant moved: forall (e: eDone, n: Node) :: inflight e && e targets n && e.moved ==>
        n.executed < sizeof(log().entries);
    invariant entries: forall (l: Log, i: int) :: !(l is Start) && 0 <= i && i < sizeof(l.entries) ==>
        1 <= l.entries[i] && l.entries[i] <= ntx();
}

// MCReplicatedLog.cfg: INVARIANTS TypeOK and Safety, three nodes and two transactions; APReplicatedLog.cfg: Safety,
// two nodes; the proof is for any. MCReplicatedLog's PROPERTY Convergence is PTst's.
Proof MCReplicatedLog_cfg {
    prove setup, turns, Safety;
}
Proof APReplicatedLog_cfg {
    prove setup, turns, Safety;
}
