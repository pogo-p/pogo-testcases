// check: schedules=5000 max-steps=400 ints=0..4
init-condition ticks() == 4;

// MCtcp.cfg's world: A active-opens and B passive-opens (MCInit); with !opens() no other open (SingleActiveOpen)
machine MC {
    start state Init {
        entry {
            var a: machine;
            var b: machine;
            a = new Peer();
            b = new Peer();
            send a, eCmd, (cmd = ACTIVE_OPEN,);
            send b, eCmd, (cmd = PASSIVE_OPEN,);
        }
    }
}

// Inv: with no segment on its way to either peer, one is ESTABLISHED just when the other is
spec Agree observes eConn {
    var st: map[machine, Conn];
    var out: map[machine, int];
    var next: map[machine, int];

    start state Watching {
        on eConn do (c: (p: machine, st: Conn, out: int, next: int)) {
            var p: machine;
            var q: machine;
            st[c.p] = c.st;
            out[c.p] = c.out;
            next[c.p] = c.next;
            foreach (p in keys(st)) {
                foreach (q in keys(st)) {
                    if (p != q && next[p] == out[q] && next[q] == out[p]) {
                        assert (st[p] == ESTABLISHED) == (st[q] == ESTABLISHED),
                            "Inv: no segment on its way, and only one peer is ESTABLISHED";
                    }
                }
            }
        }
    }
}

// Prop, under MCtcp.cfg's SingleActiveOpen: a peer in SYN-SENT ends up ESTABLISHED, LISTEN or CLOSED. Opening again
// fails it as in TLA (a simultaneous open stops both peers in SYN-RECEIVED)
spec Opened observes eConn {
    var syn: set[machine];

    start cold state Done {
        on eConn do (c: (p: machine, st: Conn, out: int, next: int)) {
            Track(c.p, c.st);
        }
    }
    hot state Waiting {
        on eConn do (c: (p: machine, st: Conn, out: int, next: int)) {
            Track(c.p, c.st);
        }
    }

    fun Track(p: machine, st: Conn) {
        if (st == SYN_SENT) {
            syn += (p);
        } else if (st == ESTABLISHED || st == LISTEN || st == CLOSED) {
            syn -= (p);
        }
        if (sizeof(syn) > 0 && !opens()) {
            goto Waiting;
        }
        goto Done;
    }
}

test tcMC [main=MC]: assert Agree, Opened in { MC, Peer };
