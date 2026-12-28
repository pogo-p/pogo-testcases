// AllocatorImplementation.tla as P: SchedulingAllocator.p's allocator with clients that keep their own requests and
// holding and talk to it over TLA's network, waiting for no answer: its request, allocate and return messages are
// eRequest, eGrant and eReturn. Request and Return are a client's own step (eTry), RReq, RRet, Allocate and Schedule
// the allocator's (eAllocate, eSchedule; RAlloc the client's on eGrant). TLA's sched is each scheduled client's place
// in line, as in SchedulingAllocator.p. P differs: Allocate and Return move one resource a step, and Schedule appends
// one client a step, which reaches the same states. RReq waits until alloc[c] = {}: the allocator keeps a request
// that comes earlier in pending and takes it with the return that empties alloc[c]. The spec Sched is the
// SchedulingAllocator the allocator implements, told of each of its steps.

event eRequest: (c: Client, S: set[int]);
event eReturn: (c: Client, r: int);
event eGrant: (c: Client, r: int);
event eAllocate; // the allocator's own steps
event eSchedule;
event eTry;      // a client's own step: request, or return
event eTook: (c: Client, S: set[int]); // RReq, told to Sched
event eFreed: (c: Client, r: int);     // RRet
event eQueued: (c: machine);           // Schedule

pure resources(): int; // Resources are 0 .. resources() - 1
pure allocator(): machine;
init-condition allocator() is Allocator;
init-condition forall (a: Allocator) :: a == allocator();

machine Allocator {
    var unsat: map[machine, set[int]];
    var alloc: map[machine, set[int]];
    var taken: set[int];               // the resources not available
    var queued: set[machine];          // Range(sched)
    var place: map[machine, int];      // sched, as each one's place in line
    var next: int;                     // the place the next one scheduled gets
    var pending: map[machine, set[int]]; // requests received before alloc[c] = {}

    start state Start {
        entry {
            send this, eSchedule;
            send this, eAllocate;
            goto Serving;
        }
    }
    state Serving {
        // RReq, once alloc[c] = {}
        on eRequest do (m: (c: Client, S: set[int])) {
            if (m.c in alloc && sizeof(alloc[m.c]) > 0) {
                pending[m.c] = m.S;
            } else {
                Take(m.c, m.S);
            }
        }
        // RRet
        on eReturn do (m: (c: Client, r: int)) {
            alloc[m.c] -= (m.r);
            taken -= (m.r);
            announce eFreed, (c = m.c, r = m.r);
            if (sizeof(alloc[m.c]) == 0 && m.c in pending) {
                Take(m.c, pending[m.c]);
                pending -= (m.c);
            }
        }
        // Schedule, one client of toSchedule
        on eSchedule do {
            var c: machine;
            if (sizeof(unsat) > 0) {
                c = choose(unsat);
                if (sizeof(unsat[c]) > 0 && !(c in queued)) {
                    queued += (c);
                    place[c] = next;
                    next = next + 1;
                    announce eQueued, (c = c,);
                }
            }
            send this, eSchedule;
        }
        // Allocate(c, {r}): r available and in unsat[c], c scheduled and nobody before it asking for r
        on eAllocate do {
            var c: machine;
            var d: machine;
            var r: int;
            var first: bool;
            var asked: set[machine];
            if (sizeof(queued) > 0) {
                c = choose(queued);
                r = choose(unsat[c]);
                first = true;
                foreach (d in queued)
                    invariant forall (x: machine) :: x in asked ==> x in queued;
                    invariant first ==> forall (x: machine) :: x in asked && place[x] < place[c] ==> !(r in unsat[x]);
                {
                    if (place[d] < place[c] && r in unsat[d]) {
                        first = false;
                    }
                    asked += (d);
                }
                if (asked == queued && first && !(r in taken)) {
                    unsat[c] -= (r);
                    alloc[c] += (r);
                    taken += (r);
                    if (sizeof(unsat[c]) == 0) {
                        queued -= (c);
                        place -= (c);
                    }
                    send c, eGrant, (c = c as Client, r = r);
                }
            }
            send this, eAllocate;
        }
    }

    fun Take(c: Client, S: set[int]) {
        unsat[c] = S;
        if (!(c in alloc)) {
            alloc[c] = default(set[int]);
        }
        announce eTook, (c = c, S = S);
    }
}
init-condition forall (a: Allocator) :: a.unsat == default(map[machine, set[int]]) &&
    a.alloc == default(map[machine, set[int]]) && a.taken == default(set[int]) &&
    a.queued == default(set[machine]) && a.place == default(map[machine, int]) && a.next == 0 &&
    a.pending == default(map[machine, set[int]]);

machine Client {
    var requests: set[int];
    var holding: set[int];

    start state Start {
        entry {
            send this, eTry;
            goto Running;
        }
    }
    state Running {
        // RAlloc
        on eGrant do (m: (c: Client, r: int)) {
            holding += (m.r);
            requests -= (m.r);
        }
        // Request(c, S), any S not empty, once it wants and holds nothing; Return(c, {r}) for any r it holds
        on eTry do {
            var r: int;
            var S: set[int];
            if (sizeof(requests) == 0 && sizeof(holding) == 0) {
                while (r < resources()) {
                    if ($) {
                        S += (r);
                    }
                    r = r + 1;
                }
                if (sizeof(S) > 0) {
                    requests = S;
                    send allocator(), eRequest, (c = this, S = S);
                }
            } else if (sizeof(holding) > 0 && $) {
                r = choose(holding);
                holding -= (r);
                send allocator(), eReturn, (c = this, r = r);
            }
            send this, eTry;
        }
    }
}
init-condition forall (c: Client) :: c.requests == default(set[int]) && c.holding == default(set[int]);

// PROPERTY SchedAllocator: the allocator's steps are SchedulingAllocator's
spec Sched observes eTook, eGrant, eFreed, eQueued {
    var unsat: map[machine, set[int]];
    var alloc: map[machine, set[int]];
    var taken: set[int];
    var queued: set[machine];
    var place: map[machine, int];
    var next: int;
    start state Watching {
        on eTook do (m: (c: Client, S: set[int])) {
            assert sizeof(m.S) > 0, "requests nothing";
            assert !(m.c in unsat) || (sizeof(unsat[m.c]) == 0 && sizeof(alloc[m.c]) == 0), "Request(c, S) not enabled";
            unsat[m.c] = m.S;
            if (!(m.c in alloc)) {
                alloc[m.c] = default(set[int]);
            }
        }
        on eQueued do (m: (c: machine)) {
            assert m.c in unsat && sizeof(unsat[m.c]) > 0 && !(m.c in queued), "Schedule not enabled";
            queued += (m.c);
            place[m.c] = next;
            next = next + 1;
        }
        on eGrant do (m: (c: Client, r: int)) {
            var d: machine;
            var first: bool;
            var asked: set[machine];
            assert m.c in queued && m.r in unsat[m.c] && !(m.r in taken), "Allocate(c, S) not enabled";
            first = true;
            foreach (d in queued)
                invariant forall (x: machine) :: x in asked ==> x in queued;
                invariant first ==> forall (x: machine) :: x in asked && place[x] < place[m.c] ==> !(m.r in unsat[x]);
                invariant !first ==> exists (x: machine) :: x in asked && place[x] < place[m.c] && m.r in unsat[x];
            {
                if (place[d] < place[m.c] && m.r in unsat[d]) {
                    first = false;
                }
                asked += (d);
            }
            assert first || asked != queued, "Allocate(c, S) to a client after one asking for it";
            unsat[m.c] -= (m.r);
            alloc[m.c] += (m.r);
            taken += (m.r);
            if (sizeof(unsat[m.c]) == 0) {
                queued -= (m.c);
                place -= (m.c);
            }
        }
        on eFreed do (m: (c: Client, r: int)) {
            assert m.c in alloc && m.r in alloc[m.c], "Return(c, S) not enabled";
            alloc[m.c] -= (m.r);
            taken -= (m.r);
        }
    }
}
init-condition Sched.unsat == default(map[machine, set[int]]) && Sched.alloc == default(map[machine, set[int]]) &&
    Sched.taken == default(set[int]) && Sched.queued == default(set[machine]) &&
    Sched.place == default(map[machine, int]) && Sched.next == 0;

// what c holds by the allocator's account: in its hands, allocated on the way, or returned on the way
pure held(c: Client, r: int): bool = r in c.holding || (exists (g: eGrant) :: inflight g && g.c == c && g.r == r) ||
    (exists (e: eReturn) :: inflight e && e.c == c && e.r == r);
// what c asks for by the allocator's account: unsat, requested on the way or kept back, or allocated on the way
pure asks(a: Allocator, c: Client, r: int): bool = (c in a.unsat && r in a.unsat[c]) ||
    (exists (e: eRequest) :: inflight e && e.c == c && r in e.S) || (c in a.pending && r in a.pending[c]) ||
    (exists (g: eGrant) :: inflight g && g.c == c && g.r == r);

// Requests and returns go to the one allocator, allocations to their client; each has one own step on its way
Lemma routing {
    invariant one_allocator: forall (a: Allocator) :: a == allocator();
    invariant allocator_is: allocator() is Allocator;
    invariant request_to: forall (e: eRequest, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant return_to: forall (e: eReturn, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant grant_to: forall (e: eGrant, m: machine) :: sent e && e targets m ==> m == e.c && m is Client;
    invariant try_to: forall (e: eTry, m: machine) :: sent e && e targets m ==> m is Client;
    invariant own_to: forall (e: event, m: machine) :: sent e && e targets m && (e is eAllocate || e is eSchedule) ==>
        m == allocator();
    invariant one_allocate: forall (e: eAllocate, f: eAllocate) :: inflight e && inflight f ==> e == f;
    invariant one_schedule: forall (e: eSchedule, f: eSchedule) :: inflight e && inflight f ==> e == f;
    invariant own_serving: forall (e: event, a: Allocator) :: inflight e && (e is eAllocate || e is eSchedule) ==>
        a is Serving;
    invariant starting: forall (a: Allocator, c: machine) :: a is Start ==> !(c in a.alloc) && !(c in a.unsat) &&
        !(c in a.queued) && !(c in a.pending);
    invariant try_one: forall (e: eTry, f: eTry, c: Client) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant try_running: forall (e: eTry, c: Client) :: inflight e && e targets c ==> c is Running;
}
// TLA's Invariant on the network: a client's requests and holding are the allocator's unsat and alloc, give or take
// messages on their way, and it has one request on its way at most
Lemma accounts {
    invariant same_keys: forall (a: Allocator, c: machine) :: c in a.unsat == c in a.alloc;
    invariant clients: forall (a: Allocator, c: machine) :: (c in a.alloc || c in a.pending) ==> c is Client;
    invariant alloc_held: forall (a: Allocator, c: Client, r: int) :: c in a.alloc && r in a.alloc[c] ==> held(c, r);
    invariant held_alloc: forall (a: Allocator, c: Client, r: int) :: held(c, r) ==> c in a.alloc && r in a.alloc[c];
    invariant requests_asks: forall (a: Allocator, c: Client, r: int) :: r in c.requests == asks(a, c, r);
    invariant grant_unheld: forall (g: eGrant) :: inflight g ==> !(g.r in g.c.holding);
    invariant grant_unsat: forall (a: Allocator, g: eGrant) :: inflight g && g.c in a.unsat ==>
        !(g.r in a.unsat[g.c]);
    invariant returning: forall (e: eReturn) :: inflight e ==> !(e.r in e.c.holding);
    invariant grant_one: forall (g: eGrant, h: eGrant) :: inflight g && inflight h && g.c == h.c && g.r == h.r ==>
        g == h;
    invariant return_one: forall (e: eReturn, f: eReturn) :: inflight e && inflight f && e.c == f.c && e.r == f.r ==>
        e == f;
    invariant grant_not_returned: forall (g: eGrant, e: eReturn) :: inflight g && inflight e && g.c == e.c ==>
        g.r != e.r;
    // a request on its way or kept back is the client's only one, and nothing else of it is outstanding
    invariant request_one: forall (e: eRequest, f: eRequest) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant request_alone: forall (a: Allocator, e: eRequest) :: inflight e ==> !(e.c in a.pending) &&
        e.c.requests == e.S && sizeof(e.S) > 0 && sizeof(e.c.holding) == 0 &&
        (e.c in a.unsat ==> sizeof(a.unsat[e.c]) == 0) && forall (g: eGrant) :: inflight g ==> g.c != e.c;
    invariant pending_alone: forall (a: Allocator, c: Client) :: c in a.pending ==> c.requests == a.pending[c] &&
        sizeof(a.pending[c]) > 0 && sizeof(c.holding) == 0 && c in a.alloc && sizeof(a.alloc[c]) > 0 &&
        sizeof(a.unsat[c]) == 0 && forall (g: eGrant) :: inflight g ==> g.c != c;
}
// taken is what alloc holds, and a client's unsat and alloc don't meet
Theorem Available {
    invariant taken: forall (a: Allocator, c: machine, r: int) :: c in a.alloc && r in a.alloc[c] ==> r in a.taken;
    invariant taken_alloc: forall (a: Allocator, r: int) :: r in a.taken ==>
        exists (c: machine) :: c in a.alloc && r in a.alloc[c];
    invariant unsat_unheld: forall (a: Allocator, c: machine, r: int) :: c in a.unsat && r in a.unsat[c] ==>
        !(r in a.alloc[c]);
    invariant alloc_mutex: forall (a: Allocator, c: machine, d: machine, r: int) :: c != d && c in a.alloc &&
        d in a.alloc && r in a.alloc[c] ==> !(r in a.alloc[d]);
}
// ResourceMutex, over what the clients hold
Theorem ResourceMutex {
    invariant mutex: forall (c: Client, d: Client, r: int) :: r in c.holding && r in d.holding ==> c == d;
}
// The schedule: its clients, their places, and that an unscheduled client asking for resources holds none
Lemma schedule {
    invariant queued_place: forall (a: Allocator, c: machine) :: c in a.queued == c in a.place;
    invariant queued_unsat: forall (a: Allocator, c: machine) :: c in a.queued ==> c in a.unsat;
    invariant places: forall (a: Allocator, c: machine, d: machine) :: c in a.queued && d in a.queued && c != d ==>
        a.place[c] != a.place[d];
    invariant before_next: forall (a: Allocator, c: machine) :: c in a.queued ==> a.place[c] < a.next;
    invariant unscheduled: forall (a: Allocator, c: machine) :: c in a.unsat && !(c in a.queued) &&
        sizeof(a.unsat[c]) > 0 ==> sizeof(a.alloc[c]) == 0;
}
// Sched!AllocatorInvariant. Its second conjunct, that a client in toSchedule asks for something, is toSchedule's
// definition.
Theorem AllocatorInvariant {
    invariant scheduled_ask: forall (a: Allocator, c: machine) :: c in a.queued ==> sizeof(a.unsat[c]) > 0;
    invariant earlier_unheld: forall (a: Allocator, c: machine, d: machine, r: int) :: c in a.queued &&
        d in a.queued && a.place[d] < a.place[c] && r in a.alloc[c] ==> !(r in a.unsat[d]);
    invariant prev_resources: forall (a: Allocator, c: machine, r: int) :: c in a.queued && r in a.unsat[c] ==>
        !(r in a.taken) ||
        (exists (d: machine) :: d in a.queued && a.place[d] < a.place[c] && (r in a.unsat[d] || r in a.alloc[d])) ||
        (exists (e: machine) :: e in a.alloc && !(e in a.queued) && r in a.alloc[e]);
}
// Sched's state is the allocator's
Theorem Refinement {
    invariant same_unsat: forall (a: Allocator) :: Sched.unsat == a.unsat;
    invariant same_alloc: forall (a: Allocator) :: Sched.alloc == a.alloc;
    invariant same_taken: forall (a: Allocator) :: Sched.taken == a.taken;
    invariant same_queued: forall (a: Allocator) :: Sched.queued == a.queued;
    invariant same_place: forall (a: Allocator) :: Sched.place == a.place;
    invariant same_next: forall (a: Allocator) :: Sched.next == a.next;
}

// AllocatorImplementation.cfg: INVARIANTS TypeInvariant ResourceMutex Invariant, for 3 clients and 2 resources; here
// any. TypeInvariant is P's typing, Invariant accounts and AllocatorInvariant. PROPERTY SchedAllocator is Sched for its
// steps; its liveness (ClientsWillReturn, ClientsWillObtain, InfOftenSatisfied) is PTst's specs.
Proof AllocatorImplementation_cfg {
    // one command: Sched's asserts are checked in each
    prove routing, accounts, Available, ResourceMutex, schedule, AllocatorInvariant, Refinement;
}

// AllocatorImplementation_proof.tla: THEOREM TypeCorrect is P's typing; ResourceMutex is proved as well
Proof AllocatorImplementation_proof {
    prove routing, accounts, Available, ResourceMutex, schedule, AllocatorInvariant, Refinement;
}
