// A lock that hands out a number with each grant, and a store that takes no write with an older number than its last.
// Each client locks, writes and unlocks Rounds() times. Lock.tla takes the same steps.

fun Clients(): int { return 3; }
fun Rounds(): int { return 1; }

event eStart;
event eLock: Client;
event eGrant: int;
event eUnlock;
event eWrite: int;

machine Server {
    var waiting: seq[Client];
    var held: bool;
    var number: int;
    start state Serving {
        on eLock do (c: Client) {
            if (held) {
                waiting += (sizeof(waiting), c);
            } else {
                held = true;
                number = number + 1;
                send c, eGrant, number;
            }
        }
        on eUnlock do {
            var c: Client;
            if (sizeof(waiting) == 0) {
                held = false;
            } else {
                c = waiting[0];
                waiting -= (0);
                number = number + 1;
                send c, eGrant, number;
            }
        }
    }
}

machine Store {
    var last: int;
    start state Storing {
        on eWrite do (number: int) {
            assert number > last, "an old write";
            last = number;
        }
    }
}

machine Client {
    var server: Server;
    var store: Store;
    var round: int;
    start state Working {
        entry (c: (server: Server, store: Store)) {
            server = c.server;
            store = c.store;
        }
        on eStart do {
            send server, eLock, this;
        }
        on eGrant do (number: int) {
            round = round + 1;
            send store, eWrite, number;
            send server, eUnlock;
            if (round < Rounds()) {
                send server, eLock, this;
            }
        }
    }
}

machine Main {
    start state Init {
        entry {
            var server: Server;
            var store: Store;
            var all: set[Client];
            var c: Client;
            server = new Server();
            store = new Store();
            while (sizeof(all) < Clients()) {
                all += (new Client((server = server, store = store)));
            }
            foreach (c in all) {
                send c, eStart;
            }
        }
    }
}
test tcLock [main=Main]: { Main, Server, Store, Client };
