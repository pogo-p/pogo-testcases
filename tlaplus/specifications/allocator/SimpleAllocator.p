// SimpleAllocator.tla as P: an Allocator machine holding TLA's unsat and alloc for every client, and a Client machine
// per client. TLA's variables are shared state, so each client step is a request the allocator serves in one step, and
// the client waits for its answer: Request(c, S) is eRequest, Return(c, S) eReturn. Allocate(c, S) is the allocator's
// own step (eAllocate), and it tells c with eGrant. The guards on the allocator's state are asserts where it serves the
// request: what the client was told is enough. A client's requests and holding are TLA's unsat[c] and alloc[c] as it
// knows them. P differs: Allocate and Return move one resource a step. A set S splits into steps that TLA allows one
// by one (a part of a request may be allocated or returned), so the same states are reachable.

// Ready goes through the clients only to collect a set, so their order makes no difference
//pogo:unordered

event eRequest: (c: Client, S: set[int]);
event eRequested;
event eReturn: (c: Client, r: int);
event eReturned;
event eGrant: (c: Client, r: int);
event eAllocate; // the allocator's own step
event eTry;      // a client's own step: request, or return

pure resources(): int; // Resources are 0 .. resources() - 1
pure allocator(): machine;
init-condition allocator() is Allocator;
init-condition forall (a: Allocator) :: a == allocator();

machine Allocator {
    var unsat: map[machine, set[int]];
    var alloc: map[machine, set[int]];
    var taken: set[int]; // the resources not available

    start state Start {
        entry {
            send this, eAllocate;
            goto Serving;
        }
    }
    state Serving {
        on eRequest do (m: (c: Client, S: set[int])) {
            assert !(m.c in unsat) || (sizeof(unsat[m.c]) == 0 && sizeof(alloc[m.c]) == 0), "unsat or alloc not empty";
            unsat[m.c] = m.S;
            if (!(m.c in alloc)) {
                alloc[m.c] = default(set[int]);
            }
            send m.c, eRequested;
        }
        on eReturn do (m: (c: Client, r: int)) {
            assert m.c in alloc && m.r in alloc[m.c], "returns what it doesn't hold";
            alloc[m.c] -= (m.r);
            taken -= (m.r);
            send m.c, eReturned;
        }
        // Allocate(c, {r}) for any client c and r in available \cap unsat[c]; the fair pick is its SF, per client
        on eAllocate do {
            var ready: set[machine];
            var c: machine;
            var r: int;
            ready = Ready();
            if (sizeof(ready) > 0) {
                c = choose(ready, ready);
                r = choose(Free(c));
                unsat[c] -= (r);
                alloc[c] += (r);
                taken += (r);
                send c, eGrant, (c = c as Client, r = r);
            }
            send this, eAllocate;
        }
    }

    // the clients Allocate is enabled for
    fun Ready(): set[machine] {
        var c: machine;
        var ready: set[machine];
        foreach (c in keys(unsat))
            invariant forall (d: machine) :: d in ready ==> d in unsat &&
                (exists (r: int) :: r in unsat[d] && !(r in taken));
        {
            if (sizeof(Free(c)) > 0) {
                ready += (c);
            }
        }
        return ready;
    }
    // available \cap unsat[c]
    fun Free(c: machine): set[int] {
        var r: int;
        var free: set[int];
        foreach (r in unsat[c])
            invariant forall (q: int) :: q in free ==> q in unsat[c] && !(q in taken);
            invariant forall (q: int) :: q in visited && !(q in taken) ==> q in free;
        {
            if (!(r in taken)) {
                free += (r);
            }
        }
        return free;
    }
}
init-condition forall (a: Allocator) :: a.unsat == default(map[machine, set[int]]) &&
    a.alloc == default(map[machine, set[int]]) && a.taken == default(set[int]);

machine Client {
    var wanted: set[int];  // unsat[c] and the grants on their way
    var holding: set[int]; // alloc[c] but for the grants on their way and the return being served

    start state Start {
        entry {
            send this, eTry;
            goto Idle;
        }
    }
    // Request(c, S), any S not empty
    state Idle {
        on eTry do {
            var r: int;
            var S: set[int];
            while (r < resources()) {
                if ($) {
                    S += (r);
                }
                r = r + 1;
            }
            if (sizeof(S) == 0) {
                send this, eTry;
                return;
            }
            wanted = S;
            send allocator(), eRequest, (c = this, S = S);
            goto Requesting;
        }
    }
    state Requesting {
        defer eGrant;
        on eRequested do {
            send this, eTry;
            goto Using;
        }
    }
    // Return(c, {r}) for any r it holds, until it holds nothing and wants nothing
    state Using {
        on eGrant do (m: (c: Client, r: int)) { Grant(m.r); }
        on eTry do {
            var r: int;
            if (sizeof(holding) > 0 && $$) { // fair: WF on Return
                r = choose(holding);
                holding -= (r);
                send allocator(), eReturn, (c = this, r = r);
                goto Returning;
            }
            send this, eTry;
            if (sizeof(holding) == 0 && sizeof(wanted) == 0) {
                goto Idle;
            }
        }
    }
    state Returning {
        on eGrant do (m: (c: Client, r: int)) { Grant(m.r); }
        on eReturned do {
            send this, eTry;
            goto Using;
        }
    }

    fun Grant(r: int) {
        holding += (r);
        wanted -= (r);
    }
}
init-condition forall (c: Client) :: c.wanted == default(set[int]) && c.holding == default(set[int]);

// what c holds by the allocator's account: in its hands, granted on the way, or returned on the way
pure held(c: Client, r: int): bool = r in c.holding || (exists (g: eGrant) :: inflight g && g targets c && g.r == r) ||
    (exists (e: eReturn) :: inflight e && e.c == c && e.r == r);

// Requests and returns go to the one allocator, answers and grants to clients; each has one own step on its way
Lemma routing {
    invariant one_allocator: forall (a: Allocator) :: a == allocator();
    invariant allocator_is: allocator() is Allocator;
    invariant request_to: forall (e: eRequest, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant return_to: forall (e: eReturn, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant to_clients: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eRequested || e is eReturned || e is eGrant || e is eTry) ==> m is Client;
    invariant allocate_to: forall (e: eAllocate, m: machine) :: sent e && e targets m ==> m == allocator();
    invariant one_allocate: forall (e: eAllocate, f: eAllocate) :: inflight e && inflight f ==> e == f;
    invariant allocate_serving: forall (e: eAllocate, a: Allocator) :: inflight e ==> a is Serving;
    invariant starting: forall (a: Allocator, c: machine) :: a is Start ==> !(c in a.alloc) && !(c in a.unsat);
    invariant try_one: forall (e: eTry, f: eTry, c: Client) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant try_when: forall (e: eTry, c: Client) :: inflight e && e targets c ==> c is Idle || c is Using;
}
// A client has one request or return at the allocator at a time, and waits for its answer
Lemma one_at_a_time {
    invariant request_from: forall (e: eRequest) :: inflight e ==> e.c is Requesting && e.c.wanted == e.S;
    invariant requested: forall (e: eRequested, c: Client) :: inflight e && e targets c ==> c is Requesting;
    invariant request_one: forall (e: eRequest, f: eRequest) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant requested_one: forall (e: eRequested, f: eRequested, c: Client) :: inflight e && inflight f &&
        e targets c && f targets c ==> e == f;
    invariant not_both: forall (e: eRequest, f: eRequested) :: inflight e && inflight f ==> !(f targets e.c);
    invariant waiting: forall (c: Client) :: c is Requesting ==> (exists (e: eRequest) :: inflight e && e.c == c) ||
        (exists (e: eRequested) :: inflight e && e targets c);
    invariant return_from: forall (e: eReturn) :: inflight e ==> e.c is Returning;
    invariant returned: forall (e: eReturned, c: Client) :: inflight e && e targets c ==> c is Returning;
    invariant return_one: forall (e: eReturn, f: eReturn) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant returned_one: forall (e: eReturned, f: eReturned, c: Client) :: inflight e && inflight f &&
        e targets c && f targets c ==> e == f;
    invariant not_both_returns: forall (e: eReturn, f: eReturned) :: inflight e && inflight f ==> !(f targets e.c);
}
// The allocator's unsat and alloc are what the client was told, give or take messages on their way
Lemma accounts {
    invariant same_keys: forall (a: Allocator, c: machine) :: c in a.unsat == c in a.alloc;
    invariant clients: forall (a: Allocator, c: machine) :: c in a.alloc ==> c is Client;
    invariant alloc_held: forall (a: Allocator, c: Client, r: int) :: c in a.alloc && r in a.alloc[c] ==> held(c, r);
    invariant held_alloc: forall (a: Allocator, c: Client, r: int) :: held(c, r) ==> c in a.alloc && r in a.alloc[c];
    invariant grant_wanted: forall (g: eGrant, c: Client) :: inflight g && g targets c ==> g.r in c.wanted &&
        !(g.r in c.holding);
    invariant unsat_wanted: forall (a: Allocator, c: Client, r: int) :: c in a.unsat && r in a.unsat[c] ==>
        r in c.wanted;
    invariant unsat_not_granted: forall (a: Allocator, g: eGrant, c: Client) :: inflight g && g targets c &&
        c in a.unsat ==> !(g.r in a.unsat[c]);
    invariant idle_clean: forall (a: Allocator, c: Client) :: (c is Start || c is Idle) ==>
        sizeof(c.wanted) == 0 && sizeof(c.holding) == 0;
    invariant requesting: forall (c: Client) :: c is Requesting ==> sizeof(c.holding) == 0;
    invariant request_clean: forall (a: Allocator, e: eRequest) :: inflight e && e.c in a.unsat ==>
        sizeof(a.unsat[e.c]) == 0 && sizeof(a.alloc[e.c]) == 0;
    invariant returning: forall (e: eReturn) :: inflight e ==> !(e.r in e.c.holding);
    // a resource c holds by the allocator's account is in one place
    invariant grant_one: forall (g: eGrant, h: eGrant, c: Client) :: inflight g && inflight h && g targets c &&
        h targets c && g.r == h.r ==> g == h;
    invariant grant_not_returned: forall (g: eGrant, e: eReturn) :: inflight g && inflight e && g targets e.c ==>
        g.r != e.r;
}
// Allocated resources are no longer available
Theorem Available {
    invariant taken: forall (a: Allocator, c: machine, r: int) :: c in a.alloc && r in a.alloc[c] ==> r in a.taken;
}
Theorem ResourceMutex {
    invariant mutex: forall (a: Allocator, c: machine, d: machine, r: int) :: c != d && c in a.alloc && d in a.alloc &&
        r in a.alloc[c] ==> !(r in a.alloc[d]);
}

// SimpleAllocator_proof.tla: THEOREM TypeCorrect is P's typing, THEOREM Mutex is ResourceMutex, for any clients and
// resources
Proof SimpleAllocator_proof {
    prove routing, one_at_a_time, accounts, Available, ResourceMutex;
}

// SimpleAllocator.cfg: INVARIANTS TypeInvariant ResourceMutex, for 3 clients and 2 resources; here any. Its PROPERTIES
// ClientsWillReturn, ClientsWillObtain and InfOftenSatisfied are PTst's specs.
Proof SimpleAllocator_cfg {
    prove routing, one_at_a_time, accounts, Available, ResourceMutex;
}
