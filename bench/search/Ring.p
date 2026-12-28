// Leader election in a ring (Chang and Roberts): each node sends its number round, nodes with a larger one drop it, and
// the node whose number comes back leads. The numbers go down along the ring, the most messages. Ring.tla takes the same
// steps.

fun Nodes(): int { return 3; }

event eNext: Node;
event eNumber: int;
event eLeader: int;

machine Node {
    var number: int;
    var next: Node;
    start state Waiting {
        defer eNumber, eLeader;
        entry (n: int) {
            number = n;
        }
        on eNext do (n: Node) {
            next = n;
            send next, eNumber, number;
            goto Voting;
        }
    }
    state Voting {
        on eNumber do (n: int) {
            if (n > number) {
                send next, eNumber, n;
            } else if (n == number) {
                assert number == Nodes(), "the wrong leader";
                send next, eLeader, number;
            }
        }
        on eLeader do (n: int) {
            assert n == Nodes(), "the wrong leader";
            if (n != number) {
                send next, eLeader, n;
            }
        }
    }
}

machine Main {
    start state Init {
        entry {
            var all: seq[Node];
            var i: int;
            while (i < Nodes()) {
                all += (i, new Node(Nodes() - i));
                i = i + 1;
            }
            i = 0;
            while (i < Nodes()) {
                send all[i], eNext, all[Next(i)];
                i = i + 1;
            }
        }
    }
    fun Next(i: int): int {
        if (i + 1 < Nodes()) {
            return i + 1;
        }
        return 0;
    }
}
test tcRing [main=Main]: { Main, Node };
