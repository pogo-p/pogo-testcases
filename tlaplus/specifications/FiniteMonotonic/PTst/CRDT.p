// MCCRDT.cfg's and APCRDT.cfg's world: three nodes, and two; each increments once or three times (MCCRDT's bound)
// check: max-steps=400 schedules=2000 ints=0..3
init-condition limit() == 1 || limit() == 3;

event eWorld: (nodes: int);

fun Run(n: int) {
    var i: int;
    announce eWorld, (nodes = n,);
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

// Convergence: again and again, every node's view is the same; Safety, as views change
spec Converges observes eWorld, eCount {
    var n: int;
    var views: map[machine, map[machine, int]];
    start hot state Diverged {
        on eWorld do (m: (nodes: int)) { n = m.nodes; }
        on eCount do (m: (n: machine, view: map[machine, int])) {
            if (Note(m.n, m.view)) {
                goto Synced;
            }
        }
    }
    cold state Synced {
        on eCount do (m: (n: machine, view: map[machine, int])) {
            if (!Note(m.n, m.view)) {
                goto Diverged;
            }
        }
    }
    fun Note(node: machine, view: map[machine, int]): bool {
        var o: machine;
        var k: machine;
        var same: bool;
        views[node] = view;
        same = sizeof(views) == n;
        foreach (o in keys(views)) {
            foreach (k in keys(views[o])) {
                assert k in views && views[o][k] <= views[k][k], "a view is ahead of its node";
            }
            same = same && views[o] == view;
        }
        return same;
    }
}

test tcTwo [main = Two]: assert Converges, Monotone in (union { Two }, { Node });
test tcThree [main = Three]: assert Converges, Monotone in (union { Three }, { Node });
