// Poll.tla as P: one round of Slush. Each node asks K others their colour, counts the answers, flips to a colour that K
// of them have, and is done.

enum Color { Red, Blue }
type tConfig = (
    together: bool,   // send all K queries in one step, as Slush.tla does
    earlyTally: bool, // bug 1: count once all asked SO FAR have answered, not all K
    silentDone: bool  // bug 2: a node that is done no longer answers
);

event eStart: set[Node];
event eAsk; // a node's next query
event eQuery: Node;
event eReply: Color;
event eTally: int; // the answers a node counted
event eFinished: Node;

fun K(): int { return 2; }
fun Nodes(): int { return 3; }

machine Node {
    var config: tConfig;
    var color: Color;
    var unasked: set[Node];
    var asked: int;
    var red: int;
    var blue: int;
    start state Waiting {
        defer eQuery;
        entry (c: tConfig) {
            config = c;
            if ($) {
                color = Red;
            } else {
                color = Blue;
            }
        }
        on eStart do (all: set[Node]) {
            unasked = all;
            unasked -= (this);
            send this, eAsk;
            goto Polling;
        }
    }
    state Polling {
        on eAsk do {
            Ask();
            while (config.together && asked < K()) {
                Ask();
            }
            if (asked < K()) {
                send this, eAsk; // an answer may be handled before the next query
            }
        }
        on eQuery do (from: Node) {
            send from, eReply, color;
        }
        on eReply do (c: Color) {
            if (c == Red) {
                red = red + 1;
            } else {
                blue = blue + 1;
            }
            if (red + blue == asked && (config.earlyTally || asked == K())) {
                if (red >= K()) {
                    color = Red;
                } else if (blue >= K()) {
                    color = Blue;
                }
                announce eTally, red + blue;
                announce eFinished, this;
                goto Done;
            }
        }
    }
    state Done {
        ignore eAsk, eReply;
        on eQuery do (from: Node) {
            if (!config.silentDone) {
                send from, eReply, color;
            }
        }
    }
    fun Ask() {
        var p: Node;
        p = choose(unasked);
        unasked -= (p);
        asked = asked + 1;
        send p, eQuery, this;
    }
}

// Poll.tla's TallyOK
spec TallyOK observes eTally {
    start state Watching {
        on eTally do (answers: int) {
            assert answers == K(), format("a node counted {0} answers, not {1}", answers, K());
        }
    }
}

// Poll.tla's AllFinish: a schedule that ends in a hot state is a bug
spec AllFinish observes eFinished {
    var done: set[Node];
    start hot state Running {
        on eFinished do (n: Node) {
            done += (n);
            if (sizeof(done) == Nodes()) {
                goto Finished;
            }
        }
    }
    cold state Finished {}
}

fun Run(c: tConfig) {
    var all: set[Node];
    var n: Node;
    while (sizeof(all) < Nodes()) {
        all += (new Node(c));
    }
    foreach (n in all) {
        send n, eStart, all;
    }
}
machine Correct { start state Init { entry { Run((together = false, earlyTally = false, silentDone = false)); } } }
machine Together { start state Init { entry { Run((together = true, earlyTally = false, silentDone = false)); } } }
machine EarlyTally { start state Init { entry { Run((together = false, earlyTally = true, silentDone = false)); } } }
machine EarlyTallyTogether { start state Init { entry { Run((together = true, earlyTally = true, silentDone = false)); } } }
machine SilentDone { start state Init { entry { Run((together = false, earlyTally = false, silentDone = true)); } } }

test tcCorrect [main=Correct]: assert TallyOK, AllFinish in { Correct, Node };
test tcCorrectTally [main=Correct]: assert TallyOK in { Correct, Node };
test tcTogetherTally [main=Together]: assert TallyOK in { Together, Node };
test tcEarlyTally [main=EarlyTally]: assert TallyOK, AllFinish in { EarlyTally, Node };
test tcEarlyTallyTogether [main=EarlyTallyTogether]: assert TallyOK, AllFinish in { EarlyTallyTogether, Node };
test tcSilentDone [main=SilentDone]: assert TallyOK, AllFinish in { SilentDone, Node };
