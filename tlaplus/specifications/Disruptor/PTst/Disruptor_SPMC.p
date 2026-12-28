// MCDisruptor_SPMC.cfg's world with a ring of 2 slots, not 4: the writer, 3 readers, their cursors and published
// check: ints=1..4 schedules=5000 max-steps=600
machine Main {
    start state Init {
        entry {
            new Writer(); new Reader(); new Reader(); new Reader();
            new Cursor(); new Cursor(); new Cursor(); new Cursor(); new Slot(); new Slot();
        }
    }
}

// Liveliness: every reader comes to consume all that is published. Counts this world's 3 readers.
spec Consumed observes ePublish, eWrite {
    var published: int;
    var reads: map[machine, int];
    start cold state Caught { // nothing left to read, so no reader advances
        on ePublish do (m: (from: Writer, v: int)) { Publish(m.v); }
    }
    hot state Behind {
        on ePublish do (m: (from: Writer, v: int)) { Publish(m.v); }
        on eWrite do (m: (from: Reader, v: int)) { Read(m.from, m.v); }
    }

    fun Publish(v: int) {
        published = v;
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
        if (caught == 3) {
            goto Caught;
        } else {
            goto Behind;
        }
    }
}

test tcDisruptorSPMC [main=Main]: assert Consumed in { Main, Writer, Reader, Cursor, Slot };
