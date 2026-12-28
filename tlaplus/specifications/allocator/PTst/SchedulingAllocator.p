// SchedulingAllocator.cfg's and AllocatorRefinement.cfg's world: three clients and the allocator, over up to two
// resources
// check: ints=0..2 max-steps=300
// not reached, not counted: Client.Requesting on eGrant defer (a run keeps the allocator's answer before its grants)
event eWatch: (c: Client); // the client the liveness specs follow; the clients are alike

machine Main {
    start state Init {
        entry {
            var c: machine;
            new Allocator();
            c = new Client();
            announce eWatch, (c = c as Client,);
            new Client();
            new Client();
        }
    }
}

// ResourceMutex as events show it: a resource is granted again only after it was returned
spec Mutex observes eGrant, eReturn {
    var owned: set[int];
    start state Granting {
        on eGrant do (m: (c: Client, r: int)) {
            assert !(m.r in owned), "a resource granted twice";
            owned += (m.r);
        }
        on eReturn do (m: (c: Client, r: int)) { owned -= (m.r); }
    }
}

// ClientsWillObtain and InfOftenSatisfied, and SimpleAllocator's fairness: what the client asked for, it gets
spec Obtains observes eWatch, eRequest, eGrant {
    var watched: machine;
    var wanted: int;
    start cold state Start {
        on eWatch do (m: (c: Client)) {
            watched = m.c;
            goto Satisfied;
        }
    }
    cold state Satisfied {
        on eRequest do (m: (c: Client, S: set[int])) {
            if (m.c == watched) {
                wanted = sizeof(m.S);
                goto Wanting;
            }
        }
        ignore eGrant;
    }
    hot state Wanting {
        ignore eRequest;
        on eGrant do (m: (c: Client, r: int)) {
            if (m.c == watched) {
                wanted = wanted - 1;
                if (wanted == 0) {
                    goto Satisfied;
                }
            }
        }
    }
}

// ClientsWillReturn: once its request is met, the client returns all it holds
spec Returns observes eWatch, eRequest, eGrant, eReturn {
    var watched: machine;
    var wanted: int;
    var held: int;
    start cold state Start {
        on eWatch do (m: (c: Client)) {
            watched = m.c;
            goto Waiting;
        }
    }
    cold state Waiting {
        on eRequest do (m: (c: Client, S: set[int])) {
            if (m.c == watched) {
                wanted = sizeof(m.S);
            }
        }
        on eGrant do (m: (c: Client, r: int)) {
            if (m.c == watched) {
                wanted = wanted - 1;
                held = held + 1;
                if (wanted == 0) {
                    goto Returning;
                }
            }
        }
        on eReturn do (m: (c: Client, r: int)) {
            if (m.c == watched) {
                held = held - 1;
            }
        }
    }
    hot state Returning {
        ignore eRequest, eGrant;
        on eReturn do (m: (c: Client, r: int)) {
            if (m.c == watched) {
                held = held - 1;
                if (held == 0) {
                    goto Waiting;
                }
            }
        }
    }
}

test tcSchedulingAllocator [main=Main]: assert Mutex, Obtains, Returns, Simple in { Main, Allocator, Client };
