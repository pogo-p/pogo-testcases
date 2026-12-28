// CigaretteSmokers.cfg's world: three smokers and every family of offers; and two smokers
// check: exhaustive max-steps=60
// not reached, not counted: Smoker.Smoking on eOffer ignore (the dealer offers once the smoker is done)

fun Run(n: int) {
    var i: int;
    new Dealer();
    while (i < n) {
        new Smoker();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

// AtMostOne as smokers start and stop; and someone smokes again and again (FairSpec's progress)
spec Smoking observes eSmoking {
    var smoking: set[Smoker];
    start hot state Waiting {
        on eSmoking do (m: (s: Smoker, smoking: bool)) {
            Note(m.s, m.smoking);
            if (m.smoking) {
                goto Smoked;
            }
        }
    }
    cold state Smoked {
        on eSmoking do (m: (s: Smoker, smoking: bool)) {
            Note(m.s, m.smoking);
            if (!m.smoking) {
                goto Waiting;
            }
        }
    }
    fun Note(s: Smoker, lit: bool) {
        if (lit) {
            assert sizeof(smoking) == 0, "two smoking at once";
            smoking += (s);
        } else {
            smoking -= (s);
        }
    }
}

test tcTwo [main=Two]: assert Smoking in { Two, Dealer, Smoker };
test tcThree [main=Three]: assert Smoking in { Three, Dealer, Smoker };
