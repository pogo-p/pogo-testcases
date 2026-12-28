// MCDistributedReplicatedLog.cfg's world: three servers, one value, Lag 3; and two servers, Lag 1
// check: max-steps=600 schedules=2000 ints=0..3
// not reached, not counted: Cluster.Start on eAct defer (a run starts the cluster first)
init-condition nvalues() == 1;
init-condition lag() == 1 || lag() == 3;

event eWorld: (servers: int);

fun Run(n: int) {
    var i: int;
    announce eWorld, (servers = n,);
    new Cluster();
    while (i < n) {
        new Server();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

// AllExtending: again and again every server's log grows; BoundedLag, as they grow
spec Extending observes eWorld, eGrew {
    var n: int;
    var len: map[machine, int];
    var grown: set[machine];
    start hot state Waiting {
        on eWorld do (m: (servers: int)) { n = m.servers; }
        on eGrew do (m: (s: machine, len: int)) {
            Note(m.s, m.len);
            if (sizeof(grown) == n) {
                goto Grown;
            }
        }
    }
    cold state Grown {
        on eGrew do (m: (s: machine, len: int)) {
            grown = default(set[machine]);
            Note(m.s, m.len);
            goto Waiting;
        }
    }
    fun Note(s: machine, l: int) {
        var o: machine;
        assert !(s in len) || l > len[s], "a log grew by nothing";
        len[s] = l;
        grown += (s);
        foreach (o in keys(len)) {
            assert l - len[o] <= lag() && len[o] - l <= lag(), "logs too far apart";
        }
    }
}

test tcTwo [main = Two]: assert Extending in (union { Two }, { Cluster, Server });
test tcThree [main = Three]: assert Extending in (union { Three }, { Cluster, Server });
