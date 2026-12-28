// MCReplicatedLog.cfg's world: three nodes, two transactions; APReplicatedLog.cfg's: two nodes. Each writes one or
// two transactions.
// check: max-steps=600 schedules=3000 ints=0..2
// not reached, not counted: Log.Start on eTurn defer (a run starts the log first)
// not reached, not counted: Converges.Synced on eExecuted ignore (none is behind, so none executes)
init-condition ntx() == 2;
init-condition writes() == 1 || writes() == 2;

event eWorld: (nodes: int);

fun Run(n: int) {
    var i: int;
    announce eWorld, (nodes = n,);
    new Log();
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

// Convergence: again and again every node has executed the whole log; Safety, as nodes execute
spec Converges observes eWorld, eLength, eExecuted {
    var n: int;
    var len: int;
    var executed: map[machine, int];
    start hot state Behind {
        on eWorld do (m: (nodes: int)) { n = m.nodes; }
        on eLength do (m: (len: int)) { len = m.len; }
        on eExecuted do (m: (n: Node, executed: int)) {
            if (Note(m.n, m.executed)) {
                goto Synced;
            }
        }
    }
    cold state Synced {
        on eLength do (m: (len: int)) {
            len = m.len;
            goto Behind;
        }
        ignore eExecuted;
    }
    fun Note(node: machine, count: int): bool {
        var o: machine;
        var all: bool;
        assert count <= len, "a node executed past the log";
        executed[node] = count;
        all = sizeof(executed) == n;
        foreach (o in keys(executed)) {
            all = all && executed[o] == len;
        }
        return all;
    }
}

test tcTwo [main = Two]: assert Converges in (union { Two }, { Log, Node });
test tcThree [main = Three]: assert Converges in (union { Three }, { Log, Node });
