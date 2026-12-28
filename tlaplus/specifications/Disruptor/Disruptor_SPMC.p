// Disruptor_SPMC.tla as P: one producer and any number of consumers over a ring buffer of any size. Each ring slot is
// a Slot machine holding its value and who is writing or reading it (RingBuffer.tla's tracking); the producer's cursor
// published and each consumer's cursor read[r] are Cursor machines. Each request is served in one atomic step and
// answered. The Writer reads every consumer's cursor until none is a lap behind (BeginWrite's guard), writes its
// slot, ends the write and then publishes; a Reader polls published, reads the slot (asserting it holds the value
// published there, TLA's consumed history) and advances its cursor. Sequences are TLA's plus one, so 0 means none
// (TLA's -1) and a slot's 0 is NULL. IndexOf is slotOf, any map that is distinct within a lap. P differs: guards read
// cursors in steps of their own, and EndWrite's publish is a step after the slot's end of write.

event eRead: (from: machine);          // a cursor's value
event eValue: (v: int);
event eWrite: (from: Reader, v: int); // a cursor's new value
event ePublish: (from: Writer, v: int);
event eWritten;
event eBeginWrite: (from: Writer, v: int);
event eEndWrite: (from: Writer);
event eBeginRead: (from: Reader);
event eSlot: (v: int);
event eEndRead: (from: Reader);
event eDone; // a slot's answer to the rest

pure size(): int;                   // Size
pure maxPublished(): int;           // StateConstraint's bound, any in proofs
pure readers(): set[machine];       // Readers
pure writer(): Writer;              // Writers, exactly one
pure published(): Cursor;
pure cursor(r: Reader): Cursor;     // read[r]
pure slotOf(s: int): Slot;          // IndexOf
init-condition size() > 0 && maxPublished() > 0;
init-condition forall (m: machine) :: m in readers() == (m is Reader);
init-condition forall (w: Writer) :: w == writer();
init-condition published() is Cursor && forall (r: Reader) :: cursor(r) is Cursor && cursor(r) != published();
init-condition forall (r: Reader, q: Reader) :: r != q ==> cursor(r) != cursor(q);
init-condition forall (s: int) :: slotOf(s) is Slot;
init-condition forall (s: int, t: int) :: s < t && t < s + size() ==> slotOf(s) != slotOf(t);

machine Cursor {
    var v: int;
    start state Serving {
        on eRead do (m: (from: machine)) { send m.from, eValue, (v = v,); }
        on eWrite do (m: (from: Reader, v: int)) {
            v = m.v;
            send m.from, eWritten;
        }
        on ePublish do (m: (from: Writer, v: int)) {
            v = m.v;
            send m.from, eWritten;
        }
    }
}
init-condition forall (c: Cursor) :: c.v == 0;

machine Slot {
    var v: int;
    var readers: set[machine];
    var writers: set[machine];
    start state Serving {
        on eBeginWrite do (m: (from: Writer, v: int)) {
            assert sizeof(readers) == 0 && sizeof(writers) == 0, "data race: a write begins on a slot in use";
            writers += (m.from);
            v = m.v;
            send m.from, eDone;
        }
        on eEndWrite do (m: (from: Writer)) {
            writers -= (m.from);
            send m.from, eDone;
        }
        on eBeginRead do (m: (from: Reader)) {
            assert sizeof(writers) == 0, "data race: a read begins on a slot being written";
            readers += (m.from);
            send m.from, eSlot, (v = v,);
        }
        on eEndRead do (m: (from: Reader)) {
            readers -= (m.from);
            send m.from, eDone;
        }
    }
}
init-condition forall (s: Slot) :: s.v == 0 && sizeof(s.readers) == 0 && sizeof(s.writers) == 0;

machine Writer {
    var next: int;            // published + 1
    var rest: set[machine];   // consumers whose cursor BeginWrite's guard hasn't seen past the lap yet
    var asked: machine;
    start state Start {
        entry {
            next = 1;
            Gate();
        }
    }
    state Gating { // Advance: min_read >= next - Size, one cursor at a time
        on eValue do (m: (v: int)) {
            if (m.v >= next - size()) {
                rest -= (asked);
            }
            Check();
        }
    }
    state Writing { // Access
        on eDone do {
            send slotOf(next), eEndWrite, (from = this,);
            goto Ending;
        }
    }
    state Ending {
        on eDone do {
            send published(), ePublish, (from = this, v = next);
            goto Publishing;
        }
    }
    state Publishing {
        on eWritten do {
            next = next + 1;
            Gate();
        }
    }
    state Done {}

    fun Gate() {
        if (next > maxPublished()) {
            goto Done;
        }
        rest = readers();
        Check();
    }
    fun Check() {
        if (sizeof(rest) == 0) {
            send slotOf(next), eBeginWrite, (from = this, v = next);
            goto Writing;
        }
        asked = choose(rest);
        send cursor(asked as Reader), eRead, (from = this,);
        goto Gating;
    }
}
init-condition forall (w: Writer) :: w.next == 0 && sizeof(w.rest) == 0;

machine Reader {
    var next: int; // read[r] + 1
    start state Start {
        entry {
            next = 1;
            Poll();
        }
    }
    state Polling { // Advance: published >= next
        on eValue do (m: (v: int)) {
            if (m.v >= next) {
                send slotOf(next), eBeginRead, (from = this,);
                goto Reading;
            } else {
                Poll();
            }
        }
    }
    state Reading { // BeginRead's read of the slot
        on eSlot do (m: (v: int)) {
            assert m.v == next, "read a value other than the one published";
            send slotOf(next), eEndRead, (from = this,);
            goto Ending;
        }
    }
    state Ending { // Access
        on eDone do {
            send cursor(this), eWrite, (from = this, v = next);
            goto Advancing;
        }
    }
    state Advancing { // EndRead's read' = next
        on eWritten do {
            next = next + 1;
            Poll();
        }
    }
    state Done {}

    fun Poll() {
        if (next > maxPublished()) { // nothing more will be published
            goto Done;
            return;
        }
        send published(), eRead, (from = this,);
        goto Polling;
    }
}
init-condition forall (r: Reader) :: r.next == 0;

Lemma system {
    invariant sizes: size() > 0 && maxPublished() > 0;
    invariant all_readers: forall (m: machine) :: m in readers() == (m is Reader);
    invariant one_writer: forall (w: Writer) :: w == writer();
    invariant cursors: published() is Cursor && forall (r: Reader) :: cursor(r) is Cursor && cursor(r) != published();
    invariant own_cursor: forall (r: Reader, q: Reader) :: r != q ==> cursor(r) != cursor(q);
    invariant slots: forall (s: int) :: slotOf(s) is Slot;
    invariant lap: forall (s: int, t: int) :: s < t && t < s + size() ==> slotOf(s) != slotOf(t);
    invariant rest: forall (w: Writer, m: machine) :: m in w.rest ==> m is Reader;
    invariant asked: forall (w: Writer) :: w is Gating ==> w.asked is Reader;
}
// Requests go where their sender means, answers back to it
Lemma routing {
    invariant read_from: forall (e: eRead, m: machine) :: sent e && e targets m ==>
        (e.from is Writer && exists (r: Reader) :: m == cursor(r)) || (e.from is Reader && m == published());
    invariant write_from: forall (e: eWrite, m: machine) :: sent e && e targets m ==> m == cursor(e.from);
    invariant publish_to: forall (e: ePublish, m: machine) :: sent e && e targets m ==> m == published();
    invariant to_slot: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eBeginWrite || e is eEndWrite || e is eBeginRead || e is eEndRead) ==> m is Slot;
    invariant answers: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eValue || e is eWritten || e is eSlot || e is eDone) ==> m is Writer || m is Reader;
    invariant from_slot: (forall (e: eBeginWrite) :: sent e ==> e.from is Writer) &&
        (forall (e: eEndWrite) :: sent e ==> e.from is Writer) &&
        (forall (e: eBeginRead) :: sent e ==> e.from is Reader) &&
        (forall (e: eEndRead) :: sent e ==> e.from is Reader) && (forall (e: eWrite) :: sent e ==> e.from is Reader) &&
        (forall (e: ePublish) :: sent e ==> e.from is Writer);
}

pure toW(e: event): bool = e targets writer();
// One request or answer of each thread's on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant w_read: forall (e: eRead) :: inflight e && e.from is Writer ==> writer() is Gating &&
        e targets cursor(writer().asked as Reader);
    invariant w_value: forall (e: eValue) :: inflight e && toW(e) ==> writer() is Gating;
    invariant w_begin: forall (e: eBeginWrite) :: inflight e ==> writer() is Writing && e.v == writer().next &&
        e targets slotOf(writer().next);
    invariant w_end: forall (e: eEndWrite) :: inflight e ==> writer() is Ending && e targets slotOf(writer().next);
    invariant w_done: forall (e: eDone) :: inflight e && toW(e) ==> writer() is Writing || writer() is Ending;
    invariant w_publish: forall (e: ePublish) :: inflight e ==> writer() is Publishing && e.v == writer().next;
    invariant w_written: forall (e: eWritten) :: inflight e && toW(e) ==> writer() is Publishing;
    invariant w_one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from is Writer &&
        f.from is Writer ==> e == f;
    invariant w_one_value: forall (e: eValue, f: eValue) :: inflight e && inflight f && toW(e) && toW(f) ==> e == f;
    invariant w_read_or_value: forall (e: eRead, f: eValue) :: inflight e && e.from is Writer && inflight f ==> !toW(f);
    invariant w_one_begin: forall (e: eBeginWrite, f: eBeginWrite) :: inflight e && inflight f ==> e == f;
    invariant w_one_end: forall (e: eEndWrite, f: eEndWrite) :: inflight e && inflight f ==> e == f;
    invariant w_one_done: forall (e: eDone, f: eDone) :: inflight e && inflight f && toW(e) && toW(f) ==> e == f;
    invariant w_begin_or_done: forall (e: eBeginWrite, f: eDone) :: inflight e && inflight f ==> !toW(f);
    invariant w_end_or_done: forall (e: eEndWrite, f: eDone) :: inflight e && inflight f ==> !toW(f);
    invariant w_one_publish: forall (e: ePublish, f: ePublish) :: inflight e && inflight f ==> e == f;
    invariant w_one_written: forall (e: eWritten, f: eWritten) :: inflight e && inflight f && toW(e) && toW(f) ==>
        e == f;
    invariant w_publish_or_written: forall (e: ePublish, f: eWritten) :: inflight e && inflight f ==> !toW(f);
    invariant r_read: forall (e: eRead) :: inflight e && e.from is Reader ==> e.from is Polling;
    invariant r_value: forall (e: eValue, r: Reader) :: inflight e && e targets r ==> r is Polling;
    invariant r_begin: forall (e: eBeginRead) :: inflight e ==> e.from is Reading && e targets slotOf(e.from.next);
    invariant r_slot: forall (e: eSlot, r: Reader) :: inflight e && e targets r ==> r is Reading;
    invariant r_end: forall (e: eEndRead) :: inflight e ==> e.from is Ending && e targets slotOf(e.from.next);
    invariant r_done: forall (e: eDone, r: Reader) :: inflight e && e targets r ==> r is Ending;
    invariant r_write: forall (e: eWrite) :: inflight e ==> e.from is Advancing && e.v == e.from.next;
    invariant r_written: forall (e: eWritten, r: Reader) :: inflight e && e targets r ==> r is Advancing;
    invariant r_one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant r_one_value: forall (e: eValue, f: eValue, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_read_or_value: forall (e: eRead, f: eValue) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_one_begin: forall (e: eBeginRead, f: eBeginRead) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant r_one_slot: forall (e: eSlot, f: eSlot, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_begin_or_slot: forall (e: eBeginRead, f: eSlot) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_one_end: forall (e: eEndRead, f: eEndRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant r_one_done: forall (e: eDone, f: eDone, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_end_or_done: forall (e: eEndRead, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant r_one_written: forall (e: eWritten, f: eWritten, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_write_or_written: forall (e: eWrite, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
}

pure pub(): int = published().v;
// a write's answer on its way: the write is served
pure answered(r: machine): bool = (exists (e: eWritten) :: inflight e && e targets r) ||
    exists (e: eDone) :: inflight e && e targets r;
// the writer has written its slot and not yet moved on
pure begun(): bool = (writer() is Writing && answered(writer())) || writer() is Ending || writer() is Publishing;
// The cursors: published trails the writer by one; a consumer's read trails it by one, and stays within a lap of
// published, as BeginWrite's guard saw
Theorem Cursors {
    invariant w_start: writer() is Start ==> pub() == 0;
    invariant w_next: (writer() is Gating || writer() is Writing || writer() is Ending || writer() is Done ||
        (writer() is Publishing && !answered(writer()))) ==> pub() == writer().next - 1;
    invariant w_published: writer() is Publishing && answered(writer()) ==> pub() == writer().next;
    invariant pub_nat: pub() >= 0;
    invariant r_start: forall (r: Reader) :: r is Start ==> cursor(r).v == 0;
    invariant r_first: forall (r: Reader) :: !(r is Start) ==> r.next >= 1;
    invariant r_next: forall (r: Reader) :: !(r is Start) && !(r is Advancing && answered(r)) ==>
        cursor(r).v == r.next - 1;
    invariant r_advanced: forall (r: Reader) :: r is Advancing && answered(r) ==> cursor(r).v == r.next;
    invariant r_polled: forall (e: eValue, r: Reader) :: inflight e && e targets r ==> e.v <= pub();
    invariant r_reading: forall (r: Reader) :: (r is Reading || r is Ending || r is Advancing) ==> r.next <= pub();
    invariant behind: forall (r: Reader) :: cursor(r).v <= pub();
    // BeginWrite's guard
    invariant w_asked: forall (e: eValue) :: inflight e && toW(e) ==> e.v <= cursor(writer().asked as Reader).v;
    invariant gated: forall (r: Reader) :: writer() is Gating && !(r in writer().rest) ==>
        cursor(r).v >= writer().next - size();
    invariant cleared: forall (r: Reader) :: (writer() is Writing || writer() is Ending || writer() is Publishing) ==>
        cursor(r).v >= writer().next - size();
    invariant lap_behind: forall (r: Reader) :: cursor(r).v >= pub() - size();
}
// RingBuffer's tracking: who is in which slot
Theorem Tracking {
    invariant writers: forall (s: Slot, m: machine) :: m in s.writers ==> m == writer() &&
        s == slotOf(writer().next) && (writer() is Writing || writer() is Ending);
    invariant writing: begun() && !(writer() is Publishing) && !(writer() is Ending && answered(writer())) ==>
        writer() in slotOf(writer().next).writers;
    invariant readers: forall (s: Slot, m: machine) :: m in s.readers ==> m is Reader &&
        s == slotOf((m as Reader).next) && ((m as Reader) is Reading || (m as Reader) is Ending);
    // out once the end is answered
    invariant w_out: writer() is Ending && answered(writer()) ==> !(writer() in slotOf(writer().next).writers);
    invariant r_out: forall (r: Reader) :: r is Ending && answered(r) ==> !(r in slotOf(r.next).readers);
}
// NoDataRaces
Theorem NoDataRaces {
    invariant no_races: forall (s: Slot, r: machine, w: machine) :: !(r in s.readers && w in s.writers);
    invariant one_writer_in: forall (s: Slot, w: machine, x: machine) :: w in s.writers && x in s.writers ==> w == x;
    invariant begin_free: forall (e: eBeginWrite, m: machine) :: inflight e ==> !(m in slotOf(e.v).readers) &&
        !(m in slotOf(e.v).writers);
}
// Each slot within the last lap holds the sequence published there, so a consumer reads what it should
Theorem Values {
    invariant lap_values: forall (q: int) :: pub() - size() < q && q <= pub() && q > 0 &&
        (q > writer().next - size() || !begun()) ==> slotOf(q).v == q;
    invariant written: begun() ==> slotOf(writer().next).v == writer().next;
    invariant slot_read: forall (e: eSlot, r: Reader) :: inflight e && e targets r ==> e.v == r.next;
}

// MCDisruptor_SPMC.cfg: INVARIANTS TypeOk NoDataRaces, PROPERTY Liveliness, for 3 readers, Size 4 and MaxPublished 10;
// here any. TypeOk is P's typing, NoDataRaces the slots' asserts too; Liveliness is PTst's spec Consumed.
Proof MCDisruptor_SPMC_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Cursors, Tracking, NoDataRaces, Values using system, routing, one_at_a_time;
}

// APDisruptor_SPMC.cfg (Apalache): INVARIANT NoDataRaces for Size 4 with no bound on what is published; here any
Proof APDisruptor_SPMC_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Cursors, Tracking, NoDataRaces, Values using system, routing, one_at_a_time;
}
