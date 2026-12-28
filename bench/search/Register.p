// A register kept by three replicas (Attiya, Bar-Noy and Dolev). The writer stores 1, 2, ... at two of them before it
// goes on. The reader loads from two, stores what it read at two, and must never read an older value than before.
// Register.tla takes the same steps.

fun Replicas(): int { return 3; }
fun Writes(): int { return 1; }
fun Reads(): int { return 1; }

event eStore: (from: machine, id: int, value: int);
event eStored: int;
event eLoad: (from: machine, id: int);
event eLoaded: (id: int, value: int);

machine Replica {
    var value: int;
    start state Serving {
        on eStore do (m: (from: machine, id: int, value: int)) {
            if (m.value > value) {
                value = m.value;
            }
            send m.from, eStored, m.id;
        }
        on eLoad do (m: (from: machine, id: int)) {
            send m.from, eLoaded, (id = m.id, value = value);
        }
    }
}

machine Writer {
    var all: set[Replica];
    var id: int; // of the write under way
    var acks: int;
    start state Writing {
        entry (rs: set[Replica]) {
            all = rs;
            Write();
        }
        on eStored do (i: int) {
            if (i == id) {
                acks = acks + 1;
                if (acks * 2 > sizeof(all)) {
                    if (id < Writes()) {
                        Write();
                    } else {
                        id = id + 1;
                        acks = 0;
                    }
                }
            }
        }
    }
    fun Write() {
        var r: Replica;
        id = id + 1;
        acks = 0;
        foreach (r in all) {
            send r, eStore, (from = this, id = id, value = id);
        }
    }
}

machine Reader {
    var all: set[Replica];
    var id: int; // of the read under way
    var acks: int;
    var value: int;
    var last: int; // the read before
    start state Init {
        entry (rs: set[Replica]) {
            all = rs;
            Load();
            goto Loading;
        }
    }
    state Loading {
        ignore eStored;
        on eLoaded do (m: (id: int, value: int)) {
            var r: Replica;
            if (m.id == id) {
                acks = acks + 1;
                if (m.value > value) {
                    value = m.value;
                }
                if (acks * 2 > sizeof(all)) {
                    assert value >= last, "read an older value than before";
                    last = value;
                    acks = 0;
                    foreach (r in all) {
                        send r, eStore, (from = this, id = id, value = value);
                    }
                    goto Storing;
                }
            }
        }
    }
    state Storing {
        ignore eLoaded;
        on eStored do (i: int) {
            if (i == id) {
                acks = acks + 1;
                if (acks * 2 > sizeof(all)) {
                    value = 0;
                    if (id < Reads()) {
                        Load();
                        goto Loading;
                    }
                    goto Done;
                }
            }
        }
    }
    state Done {
        ignore eStored, eLoaded;
    }
    fun Load() {
        var r: Replica;
        id = id + 1;
        acks = 0;
        foreach (r in all) {
            send r, eLoad, (from = this, id = id);
        }
    }
}

machine Main {
    start state Init {
        entry {
            var rs: set[Replica];
            while (sizeof(rs) < Replicas()) {
                rs += (new Replica());
            }
            new Writer(rs);
            new Reader(rs);
        }
    }
}
test tcRegister [main=Main]: { Main, Replica, Writer, Reader };
