// SyncTerminationDetection.cfg's world, smaller: N from 1 to 4 nodes
// check: max-steps=200 ints=1..4
// not reached, not counted: Detection.Running on eDetected do (a detection before termination)
// not reached, not counted: Detection.Terminated on eActive, eIdle do (a node waking after termination)
// not reached, not counted: Detection.Detected on eActive, eDetected, eIdle do (anything after detection)

// TDCorrect: eDetected only once all nodes are inactive; Quiescence: then none wakes; Liveness: termination is
// detected
spec Detection observes eActive, eIdle, eStarted, eDetected {
    var active: set[int];
    start cold state Init {
        on eActive do (m: (n: int)) {
            active += (m.n);
        }
        on eStarted do {
            if (sizeof(active) == 0) {
                goto Terminated;
            }
            goto Running;
        }
    }
    cold state Running {
        on eActive do (m: (n: int)) {
            active += (m.n);
        }
        on eIdle do (m: (n: int)) {
            active -= (m.n);
            Settle();
        }
        on eDetected do {
            assert false, "termination detected before it happened";
        }
    }
    hot state Terminated {
        on eActive, eIdle do {
            assert false, "a node woke after termination";
        }
        on eDetected goto Detected;
    }
    cold state Detected {
        on eActive, eIdle, eDetected do {
            assert false, "a node woke, or detected again, after detection";
        }
    }
    fun Settle() {
        if (sizeof(active) == 0) {
            goto Terminated;
        }
    }
}

test tcSync [main=Sync]: assert Detection in { Sync };
