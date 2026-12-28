// Two-phase commit, Rounds() transactions one after another. Commit.tla takes the same steps.

fun Participants(): int { return 3; }
fun Rounds(): int { return 1; }

event ePrepare: Coordinator;
event eVote: bool;
event eDecide: bool;

machine Coordinator {
    var all: set[Participant];
    var votes: int;
    var yes: bool;
    var round: int;
    start state Voting {
        entry (ps: set[Participant]) {
            all = ps;
            Prepare();
        }
        on eVote do (y: bool) {
            var p: Participant;
            votes = votes + 1;
            yes = yes && y;
            if (votes == sizeof(all)) {
                round = round + 1;
                foreach (p in all) {
                    send p, eDecide, yes;
                }
                if (round < Rounds()) {
                    Prepare();
                }
            }
        }
    }
    fun Prepare() {
        var p: Participant;
        votes = 0;
        yes = true;
        foreach (p in all) {
            send p, ePrepare, this;
        }
    }
}

machine Participant {
    var voted: bool;
    start state Working {
        on ePrepare do (c: Coordinator) {
            voted = $;
            send c, eVote, voted;
        }
        on eDecide do (commit: bool) {
            assert voted || !commit, "committed against a no";
            voted = false;
        }
    }
}

machine Main {
    start state Init {
        entry {
            var ps: set[Participant];
            while (sizeof(ps) < Participants()) {
                ps += (new Participant());
            }
            new Coordinator(ps);
        }
    }
}
test tcCommit [main=Main]: { Main, Coordinator, Participant };
