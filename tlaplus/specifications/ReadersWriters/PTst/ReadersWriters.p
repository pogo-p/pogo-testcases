// MC.cfg's world: three actors and the resource
machine Main {
    start state Init {
        entry { new Actor(); new Actor(); new Actor(); new Resource(); }
    }
}

// Safety, from an actor being let in to its leaving
spec Exclusion observes eGranted, eStop {
    var reading: set[machine];
    var writing: set[machine];
    start state Watching {
        on eGranted do (m: tAsk) {
            assert sizeof(writing) == 0, "let in while one writes";
            if (m.op == READ) {
                reading += (m.who);
            } else {
                assert sizeof(reading) == 0, "let in to write while one reads";
                writing += (m.who);
            }
        }
        on eStop do (m: (who: Actor)) {
            reading -= (m.who);
            writing -= (m.who);
        }
    }
}

// Liveness: an actor that asks is let in, and one let in leaves. Watched for one actor at a time, whichever asks first
// while none is watched, so for each in some schedule.
spec Liveness observes eAsk, eStop {
    var who: Actor;
    start cold state Idle {
        on eAsk do (m: tAsk) {
            who = m.who;
            goto Inside;
        }
        ignore eStop;
    }
    hot state Inside {
        ignore eAsk;
        on eStop do (m: (who: Actor)) {
            if (m.who == who) {
                goto Idle;
            }
        }
    }
}

test tcReadersWriters [main=Main]: assert Exclusion, Liveness in { Main, Actor, Resource };
