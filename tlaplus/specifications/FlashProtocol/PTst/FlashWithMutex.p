// MCFlashWithMutex.cfg's and MCFlashWithMutexLive.cfg's world: NODE = {n1, n2}, Home and one remote node; here also
// two remote nodes
// check: schedules=3000 max-steps=600 ints=0..12
init-condition acts() == 12;

fun Run(n: int) {
    var i: int;
    new Home();
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine One { start state Init { entry { Run(1); } } }
machine Two { start state Init { entry { Run(2); } } }

// CacheStateProp, CacheDataProp, MemDataProp and Lemma_5, as each step shows them
spec Coherent observes eStore, eRound, eCache, eHome {
    var curr: int;
    var prev: int;
    var st: map[machine, Cache];
    var vals: map[machine, int];
    var dirty: bool;
    var collecting: bool;
    var mem: int;
    start state Watching {
        on eStore do (m: (val: int)) { curr = m.val; }
        on eRound do { prev = curr; }
        on eCache do (m: (n: machine, cmd: Cmd, st: Cache, val: int)) {
            st[m.n] = m.st;
            vals[m.n] = m.val;
            Check();
        }
        on eHome do (m: (pending: bool, dirty: bool, collecting: bool, mem: int)) {
            dirty = m.dirty;
            collecting = m.collecting;
            mem = m.mem;
            Check();
        }
    }
    fun Check() {
        var p: machine;
        var e: int;
        foreach (p in keys(st)) {
            if (st[p] == CACHE_E) {
                e = e + 1;
                assert vals[p] == curr, "CacheDataProp: an exclusive copy isn't the last value written";
            }
            if (st[p] == CACHE_S) {
                assert collecting && vals[p] == prev || !collecting && vals[p] == curr,
                    "CacheDataProp: a shared copy isn't the value it should be";
            }
        }
        assert e <= 1, "CacheStateProp: two exclusive copies";
        assert dirty || mem == curr, "MemDataProp: memory isn't the last value written, and no one holds the line";
    }
}

// ReqProgress: no request stays outstanding forever
spec ReqProgress observes eCache {
    var asking: set[machine];
    start cold state Done {
        on eCache do (m: (n: machine, cmd: Cmd, st: Cache, val: int)) {
            if (Note(m.n, m.cmd)) {
                goto Asking;
            }
        }
    }
    hot state Asking {
        on eCache do (m: (n: machine, cmd: Cmd, st: Cache, val: int)) {
            if (!Note(m.n, m.cmd)) {
                goto Done;
            }
        }
    }
    fun Note(n: machine, cmd: Cmd): bool {
        if (cmd == NODE_None) {
            asking -= (n);
        } else {
            asking += (n);
        }
        return sizeof(asking) > 0;
    }
}

// DirProgress: the directory doesn't stay busy forever
spec DirProgress observes eHome {
    start cold state Free {
        on eHome do (m: (pending: bool, dirty: bool, collecting: bool, mem: int)) {
            if (m.pending) {
                goto Busy;
            }
        }
    }
    hot state Busy {
        on eHome do (m: (pending: bool, dirty: bool, collecting: bool, mem: int)) {
            if (!m.pending) {
                goto Free;
            }
        }
    }
}

test tcOne [main = One]: assert Coherent, ReqProgress, DirProgress in (union { One }, { Home, Node });
test tcTwo [main = Two]: assert Coherent, ReqProgress, DirProgress in (union { Two }, { Home, Node });
