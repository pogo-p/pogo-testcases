// EWD840.cfg's ring of 3 nodes, and of 1 and 4, numbered any way round
// check: max-steps=300
// not reached, not counted: Detection.Running on eDetected do (a detection before termination)
// not reached, not counted: Detection.Terminated on eAck, eAwake, eIdle, eWork do (a node waking after termination)
// not reached, not counted: Detection.Detected on eAck, eAwake, eDetected, eIdle, eWork do (anything after detection)
event eNodes: (n: int);

fun Ring(n: int) {
    var i: int;
    announce eNodes, (n = n,);
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine One { start state Init { entry { Ring(1); } } }
machine Three { start state Init { entry { Ring(3); } } }
machine Four { start state Init { entry { Ring(4); } } }

// SyncTerminationDetection, which EWD840 refines (TDSpec): it sees every node at once. TDCorrect
// (TerminationDetection): eDetected only once all nodes are passive, none about to be woken; Quiescence: then
// nothing wakes; Liveness: termination is detected
spec Detection observes eNodes, eAwake, eWork, eAck, eIdle, eDetected {
    var nodes: int;
    var awake: int;
    var active: set[machine];
    var pending: int; // messages whose receiver hasn't acknowledged being active
    start cold state Init {
        on eNodes do (m: (n: int)) {
            nodes = m.n;
            goto Running;
        }
    }
    cold state Running {
        on eAwake do (m: (n: Node, active: bool)) {
            awake = awake + 1;
            if (m.active) {
                active += (m.n);
            }
            Settle();
        }
        on eWork do {
            pending = pending + 1;
        }
        on eAck do (m: (n: Node)) {
            pending = pending - 1;
            active += (m.n);
        }
        on eIdle do (m: (n: Node)) {
            active -= (m.n);
            Settle();
        }
        on eDetected do {
            assert false, "termination detected before it happened";
        }
    }
    hot state Terminated {
        on eAwake, eWork, eAck, eIdle do {
            assert false, "a node woke after termination";
        }
        on eDetected goto Detected;
    }
    cold state Detected {
        on eAwake, eWork, eAck, eIdle, eDetected do {
            assert false, "a node woke, or detected again, after detection";
        }
    }
    fun Settle() {
        if (awake == nodes && sizeof(active) == 0 && pending == 0) {
            goto Terminated;
        }
    }
}

test tcOne [main=One]: assert Detection in { One, Node };
test tcThree [main=Three]: assert Detection in { Three, Node };
test tcFour [main=Four]: assert Detection in { Four, Node };
