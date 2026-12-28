// MultiPaxos_MC.cfg's world with a ballot more, so that a replica can lead twice: 3 replicas, 3 ballots and 3 commands,
// each a write or a read
// check: ints=1..3 worlds=200 schedules=20000 pct=4
machine Main {
    start state Init {
        entry {
            new Replica(); new Replica(); new Replica();
            new Client(); new Client(); new Client();
        }
    }
}

// Linearizability: the log is the order. An answer is the last write before its command there, and a command asked for
// after another was answered comes after it
spec Linearizability observes eRequest, eCommitNotice, eReply {
    var log: map[int, Client];
    var asked: map[Client, int]; // per command, the highest slot answered before it was asked
    var top: int;
    start state Watching {
        on eRequest do (m: (cmd: Client)) {
            if (!(m.cmd in asked)) {
                asked[m.cmd] = top;
            }
        }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) {
            assert !(m.slot in log) || log[m.slot] == m.cmd, "two commands in a slot";
            log[m.slot] = m.cmd;
        }
        on eReply do (m: (slot: int, value: Client)) {
            assert asked[log[m.slot]] < m.slot, "ordered before a command answered earlier";
            assert m.value == before(m.slot), "not the last write";
            if (m.slot > top) {
                top = m.slot;
            }
        }
    }

    fun before(slot: int): Client {
        var s: int;
        var done: set[Client];
        var value: Client;
        s = 1;
        while (s < slot) {
            if (!(log[s] in done) && isWrite(log[s])) {
                value = log[s];
            }
            done += (log[s]);
            s = s + 1;
        }
        return value;
    }
}

// CHECK_DEADLOCK: every command is answered
spec Progress observes eRequest, eCommitNotice, eReply {
    var asked: set[Client];
    var answered: set[Client];
    var log: map[int, Client];
    start cold state Idle {
        on eRequest do (m: (cmd: Client)) { Ask(m.cmd); }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) { log[m.slot] = m.cmd; }
        on eReply do (m: (slot: int, value: Client)) { Answer(log[m.slot]); }
    }
    hot state Busy {
        on eRequest do (m: (cmd: Client)) { Ask(m.cmd); }
        on eCommitNotice do (m: (bal: int, slot: int, cmd: Client, voters: set[machine])) { log[m.slot] = m.cmd; }
        on eReply do (m: (slot: int, value: Client)) { Answer(log[m.slot]); }
    }

    fun Ask(c: Client) {
        asked += (c);
        if (asked != answered) {
            goto Busy;
        }
    }
    fun Answer(c: Client) {
        answered += (c);
        if (asked == answered) {
            goto Idle;
        }
    }
}

test tcMultiPaxos [main=Main]: assert Linearizability, Progress in { Main, Replica, Client };
