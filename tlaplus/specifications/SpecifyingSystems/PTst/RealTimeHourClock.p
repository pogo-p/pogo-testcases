// MCRealTimeHourClock.cfg's world: Rho 1, MaxReal 5, SecondsPerHour 2. Without ErrorTemporal, which fails here as in
// the proof; the cfg comments out NonZeno and ImpliedTemporal, which fail too once now reaches MaxReal
// check: exhaustive max-steps=60
machine Main {
    start state Init {
        entry {
            new RTClock();
        }
    }
}

test tcMCRealTimeHourClock [main=Main]: { Main, RTClock };
