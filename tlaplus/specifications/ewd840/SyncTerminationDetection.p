// SyncTerminationDetection.tla as one machine: not a distributed program but the abstract spec EWD840 refines, whose
// DetectTermination reads every node at once. Sync holds TLA's variables, active as the set of active nodes; each
// eStep it sends itself is one of TLA's actions, among those enabled. Init takes a step per node 0 .. N-1, setting it
// active or not. Once all are inactive only DetectTermination is enabled, so it is taken (WF), and nothing after it.
// quiet (all were inactive at some point) is a history variable for Quiescence. Announcements are for PTst.

event eStep;
event eActive: (n: int); // node n is active: at Init, or by Wakeup
event eIdle: (n: int);   // Terminate(n)
event eStarted;          // Init done
event eDetected;

pure N(): int;
init-condition N() >= 1;
pure node(i: int): bool = 0 <= i && i < N();

machine Sync {
    var nodes: set[int]; // Node, those below k during Init
    var active: set[int];
    var terminationDetected: bool;
    var quiet: bool;
    var k: int;

    start state Start {
        entry {
            nodes = default(set[int]);
            active = default(set[int]);
            terminationDetected = false;
            quiet = false;
            k = 0;
            send this, eStep;
            goto Init;
        }
    }
    // Init: any node active; termination detected, maybe, if none is
    state Init {
        on eStep do {
            if (k < N()) {
                nodes += (k);
                if ($) {
                    active += (k);
                    announce eActive, (n = k,);
                }
                k = k + 1;
                send this, eStep;
            } else {
                announce eStarted;
                Settle($);
                send this, eStep;
                goto Running;
            }
        }
    }
    state Running {
        on eStep do {
            var i: int;
            var j: int;
            if (sizeof(active) == 0) { // DetectTermination
                Settle(true);
                goto Done;
            }
            i = choose(active);
            if ($) { // Terminate(i), maybe detecting termination
                active -= (i);
                announce eIdle, (n = i,);
                Settle($);
            } else { // Wakeup(i, j)
                j = choose(nodes);
                active += (j);
                announce eActive, (n = j,);
            }
            send this, eStep;
        }
    }
    state Done {}

    // with all nodes inactive: quiet, and termination detected if detect
    fun Settle(detect: bool) {
        if (sizeof(active) == 0) {
            quiet = true;
            if (detect && !terminationDetected) {
                terminationDetected = true;
                announce eDetected;
            }
        }
    }
}

// N \in Nat \ {0}
Lemma constants {
    invariant n_positive: N() >= 1;
}
// TypeOK: active is a set of nodes; one eStep at a time, none once detected
Theorem TypeOK {
    invariant init_k: forall (s: Sync, i: int) :: s is Init ==> 0 <= s.k && s.k <= N() &&
        (i in s.nodes == (0 <= i && i < s.k)) && !s.terminationDetected && !s.quiet;
    invariant nodes: forall (s: Sync, i: int) :: (s is Running || s is Done) ==> (i in s.nodes == node(i));
    invariant active: forall (s: Sync, i: int) :: !(s is Start) && i in s.active ==> i in s.nodes;
    invariant step_to: forall (e: eStep, m: machine) :: inflight e && e targets m ==> m is Sync && !(m is Start) &&
        !(m is Done);
    invariant one_step: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant detected_done: forall (s: Sync) :: s is Done ==> s.terminationDetected && sizeof(s.active) == 0;
}
// TDCorrect: termination is detected only once all nodes are inactive
Theorem TDCorrect {
    invariant td_correct: forall (s: Sync) :: !(s is Start) && s.terminationDetected ==> sizeof(s.active) == 0;
}
// Quiescence == [](terminated => []terminated): once all nodes were inactive, all still are
Theorem Quiescence {
    invariant quiescence: forall (s: Sync) :: !(s is Start) && s.quiet ==> sizeof(s.active) == 0;
}

// SyncTerminationDetection.cfg: INVARIANTS TypeOK TDCorrect, for N = 7; here any N. PROPERTIES Quiescence, proved too,
// and Liveness (terminated ~> terminationDetected) are PTst's spec Detection.
Proof SyncTerminationDetection_cfg {
    prove constants, TypeOK, TDCorrect, Quiescence;
}
// APSyncTerminationDetection.cfg: INVARIANT TypeOK TDCorrect, for Apalache
Proof APSyncTerminationDetection_cfg {
    prove constants, TypeOK, TDCorrect;
}
// SyncTerminationDetection_proof.tla: TypeCorrect, CorrectDetection, Quiescent as above; Live is PTst's
Proof SyncTerminationDetection_proof {
    prove constants, TypeOK, TDCorrect, Quiescence;
}
