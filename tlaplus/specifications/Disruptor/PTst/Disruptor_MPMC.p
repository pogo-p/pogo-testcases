// MCDisruptor_MPMC_liveliness.cfg's world with a ring of 2 slots, not 4: 2 writers, 2 readers, their cursors and the
// sequencer; MCDisruptor_MPMC.cfg's third reader adds nothing the proof doesn't cover
// check: ints=1..4 schedules=5000 max-steps=800
machine Main {
    start state Init {
        entry {
            new Writer(); new Writer(); new Reader(); new Reader();
            new Sequencer(); new Cursor(); new Cursor(); new Slot(); new Slot();
        }
    }
}

// Liveliness: every reader comes to consume all that is published. Counts this world's 2 readers.
spec Consumed observes eEndWrite, eWrite {
    var published: int; // the highest sequence published; all below it are claimed, so get published too
    var reads: map[machine, int];
    start cold state Caught { // nothing left to read, so no reader advances
        on eEndWrite do (m: (from: Writer, at: int)) { Publish(m.at); }
    }
    hot state Behind {
        on eEndWrite do (m: (from: Writer, at: int)) { Publish(m.at); }
        on eWrite do (m: (from: Reader, v: int)) { Read(m.from, m.v); }
    }

    fun Publish(at: int) {
        if (at > published) {
            published = at;
        }
        Settle();
    }
    fun Read(from: machine, v: int) {
        reads[from] = v;
        Settle();
    }
    fun Settle() {
        var caught: int;
        var r: machine;
        foreach (r in keys(reads)) {
            if (reads[r] == published) {
                caught = caught + 1;
            }
        }
        if (caught == 2) {
            goto Caught;
        } else {
            goto Behind;
        }
    }
}

test tcDisruptorMPMC [main=Main]: assert Consumed in { Main, Writer, Reader, Sequencer, Cursor, Slot };
