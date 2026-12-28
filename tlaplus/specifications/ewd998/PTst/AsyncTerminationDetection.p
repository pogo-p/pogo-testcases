// AsyncTerminationDetection.cfg's world, smaller: N from 1 to 4 nodes
// check: max-steps=200 ints=1..4
// not reached, not counted: Detection.Running on eDetected do (a detection before termination)
// not reached, not counted: Detection.Terminated on eIdle, eReceived, eSent do (a node waking after termination)
// not reached, not counted: Detection.Detected on eDetected, eIdle, eReceived, eSent do (anything after detection)

// Safe: eDetected only once all nodes are inactive with no message pending; Quiescence: then nothing happens; Live:
// termination is detected
spec Detection observes eActive, eIdle, eSent, eReceived, eStarted, eDetected {
    var active: set[int];
    var pending: int;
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
        on eSent do {
            pending = pending + 1;
        }
        on eReceived do (m: (n: int)) {
            pending = pending - 1;
            active += (m.n);
        }
        on eIdle do (m: (n: int)) {
            active -= (m.n);
            if (sizeof(active) == 0 && pending == 0) {
                goto Terminated;
            }
        }
        on eDetected do {
            assert false, "termination detected before it happened";
        }
    }
    hot state Terminated {
        on eIdle, eSent, eReceived do {
            assert false, "a node woke after termination";
        }
        on eDetected goto Detected;
    }
    cold state Detected {
        on eIdle, eSent, eReceived, eDetected do {
            assert false, "a node woke, or detected again, after detection";
        }
    }
}

test tcAsync [main=Async]: assert Detection in { Async };
