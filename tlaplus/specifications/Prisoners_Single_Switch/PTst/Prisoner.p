// Prisoner.cfg's and PrisonerLightUnknown.cfg's world (Alice counts, Bob and Eve signal) and the Solo ones (Alice
// alone), the light off or unknown
// check: exhaustive max-steps=80 ints=0..3
// not reached, not counted: Cell.Start on eCount, eVisit defer (a run starts the cell before the prisoners)

init-condition size() == 1 || size() == 3;
init-condition (size() == 3) == exists (p: Prisoner) :: p is Prisoner;

machine Three {
    start state Init {
        entry {
            new Cell();
            new Counter();
            new Prisoner();
            new Prisoner();
        }
    }
}
machine Solo {
    start state Init {
        entry {
            new Cell();
            new Counter();
        }
    }
}

// VictoryOK: the counter announces only once everyone has been in the cell; TypeOK: its count stays within
// VictoryThreshold + 1; Terminating: it announces
spec Victory observes eInCell, eCounted, eAnnounce {
    var visited: set[machine];
    var count: int;
    start hot state Playing {
        entry {
            count = 1;
        }
        on eInCell do (m: (p: machine)) {
            visited += (m.p);
        }
        on eCounted do (m: (turnedOff: bool)) {
            if (m.turnedOff) {
                count = count + 1;
            }
            assert count <= VictoryThreshold() + 1, "TypeOK: count past VictoryThreshold + 1";
        }
        on eAnnounce do {
            assert sizeof(visited) == size(), "VictoryOK: announced before everyone was in the cell";
            goto Won;
        }
    }
    cold state Won {
        ignore eInCell, eCounted;
    }
}

test tcThree [main=Three]: assert Victory in { Three, Cell, Counter, Prisoner };
test tcSolo [main=Solo]: assert Victory in { Solo, Cell, Counter, Prisoner };
