// MCDistributedReplicatedLog.cfg's world: three servers, Lag 3. InSync fails, as upstream: some server can always be
// ahead of another.
// check: exhaustive ints=0..3 expect=liveness
init-condition lag() == 3;
init-condition one() in servers() && other() in servers() && one() != other();

machine Three {
    start state Init {
        entry {
            new Cluster();
            new Server();
            new Server();
            new Server();
        }
    }
}

// InSync: again and again one's log is the same as the other's, whichever two they are
pure one(): Server;
pure other(): Server;
spec InSync observes eApart {
    start cold state Same {
        on eApart do Look;
    }
    hot state Apart {
        on eApart do Look;
    }
    fun Look(past: map[machine, int]) {
        if (past[one()] == past[other()]) {
            goto Same;
        }
        goto Apart;
    }
}

test tcThree [main = Three]: assert InSync in (union { Three }, { Cluster, Server });
