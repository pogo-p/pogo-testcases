// Disruptor_MPMC.tla as P: any number of producers and consumers over a ring buffer of any size. A ring slot is a
// Slot machine holding its value, who is writing or reading it (RingBuffer.tla's tracking) and the last sequence
// published into it; next_sequence is the Sequencer, each consumer's read[r] a Cursor. Each request is served in one
// atomic step and answered. A Writer reads next_sequence, reads every consumer's cursor until none is a lap behind it
// and claims it by compare-and-set (BeginWrite's guard and claim), then writes the slot; ending the write publishes
// it (EndWrite). A Reader begins a read only of a slot that has its next sequence published (IsPublished), asserts it
// holds that value (TLA's consumed history) and advances its cursor. Sequences are TLA's plus one, so 0 means none and
// a slot's 0 is NULL. P differs: IsPublished's parity of rounds is the sequence itself; the guard reads cursors in
// steps of its own, and a claim that lost the race starts again.

event eRead: (from: Writer);
event eValue: (v: int);
event eWrite: (from: Reader, v: int);
event eWritten;
event eReadSeq: (from: Writer);
event eClaim: (from: Writer, at: int);
event eClaimed: (ok: bool, v: int);
event eBeginWrite: (from: Writer, v: int);
event eEndWrite: (from: Writer, at: int);
event eBeginRead: (from: Reader, at: int);
event eSlot: (ok: bool, v: int);
event eEndRead: (from: Reader);
event eDone;

pure size(): int;               // Size
pure maxPublished(): int;       // StateConstraint's bound, any in proofs
pure readers(): set[machine];   // Readers
pure sequencer(): Sequencer;    // next_sequence
pure cursor(r: Reader): Cursor; // read[r]
pure slotOf(s: int): Slot;      // IndexOf
init-condition size() > 0 && maxPublished() > 0;
init-condition forall (m: machine) :: m in readers() == (m is Reader);
init-condition exists (r: Reader) :: r in readers(); // AtLeastOneReader
init-condition sequencer() is Sequencer && forall (s: Sequencer) :: s == sequencer();
init-condition forall (r: Reader) :: cursor(r) is Cursor;
init-condition forall (r: Reader, q: Reader) :: r != q ==> cursor(r) != cursor(q);
init-condition forall (s: int) :: slotOf(s) is Slot;
init-condition forall (s: int, t: int) :: s < t && t < s + size() ==> slotOf(s) != slotOf(t);

machine Sequencer {
    var v: int; // the next sequence to claim
    start state Serving {
        on eReadSeq do (m: (from: Writer)) { send m.from, eValue, (v = v,); }
        on eClaim do (m: (from: Writer, at: int)) {
            if (v == m.at) {
                v = v + 1;
                send m.from, eClaimed, (ok = true, v = m.at);
            } else {
                send m.from, eClaimed, (ok = false, v = m.at);
            }
        }
    }
}
init-condition forall (s: Sequencer) :: s.v == 0;

machine Cursor {
    var v: int;
    start state Serving {
        on eRead do (m: (from: Writer)) { send m.from, eValue, (v = v,); }
        on eWrite do (m: (from: Reader, v: int)) {
            v = m.v;
            send m.from, eWritten;
        }
    }
}
init-condition forall (c: Cursor) :: c.v == 0;

machine Slot {
    var v: int;
    var pub: int; // the last sequence published here
    var readers: set[machine];
    var writers: set[machine];
    start state Serving {
        on eBeginWrite do (m: (from: Writer, v: int)) {
            assert sizeof(readers) == 0 && sizeof(writers) == 0, "data race: a write begins on a slot in use";
            writers += (m.from);
            v = m.v;
            send m.from, eDone;
        }
        on eEndWrite do (m: (from: Writer, at: int)) {
            writers -= (m.from);
            pub = m.at;
            send m.from, eDone;
        }
        on eBeginRead do (m: (from: Reader, at: int)) {
            if (pub == m.at) {
                assert sizeof(writers) == 0, "data race: a read begins on a slot being written";
                readers += (m.from);
                send m.from, eSlot, (ok = true, v = v);
            } else {
                send m.from, eSlot, (ok = false, v = v);
            }
        }
        on eEndRead do (m: (from: Reader)) {
            readers -= (m.from);
            send m.from, eDone;
        }
    }
}
init-condition forall (s: Slot) :: s.v == 0 && s.pub == 0 && sizeof(s.readers) == 0 && sizeof(s.writers) == 0;

machine Writer {
    var at: int;           // next_sequence as read, then claimed_sequence
    var rest: set[machine]; // consumers whose cursor the guard hasn't seen past the lap yet
    var asked: machine;
    start state Start {
        entry { Advance(); }
    }
    state Sequencing { // Advance: at == next_sequence
        on eValue do (m: (v: int)) {
            at = m.v + 1;
            if (at > maxPublished()) {
                goto Done;
            }
            rest = readers();
            Check();
        }
    }
    state Gating { // Advance: min_read >= at - Size, one cursor at a time
        on eValue do (m: (v: int)) {
            if (m.v >= at - size()) {
                rest -= (asked);
            }
            Check();
        }
    }
    state Claiming {
        on eClaimed do (m: (ok: bool, v: int)) {
            if (m.ok) {
                send slotOf(at), eBeginWrite, (from = this, v = at);
                goto Writing;
            } else {
                Advance();
            }
        }
    }
    state Writing { // Access
        on eDone do {
            send slotOf(at), eEndWrite, (from = this, at = at);
            goto Ending;
        }
    }
    state Ending { // EndWrite: the slot's end and Publish
        on eDone do { Advance(); }
    }
    state Done {}

    fun Advance() {
        send sequencer(), eReadSeq, (from = this,);
        goto Sequencing;
    }
    fun Check() {
        if (sizeof(rest) == 0) {
            send sequencer(), eClaim, (from = this, at = at - 1);
            goto Claiming;
            return;
        }
        asked = choose(rest);
        send cursor(asked as Reader), eRead, (from = this,);
        goto Gating;
    }
}
init-condition forall (w: Writer) :: w.at == 0 && sizeof(w.rest) == 0;

machine Reader {
    var next: int; // read[r] + 1
    start state Start {
        entry {
            next = 1;
            Poll();
        }
    }
    state Polling { // Advance: IsPublished(next), then BeginRead
        on eSlot do (m: (ok: bool, v: int)) {
            if (m.ok) {
                assert m.v == next, "read a value other than the one published";
                send slotOf(next), eEndRead, (from = this,);
                goto Ending;
            } else {
                Poll();
            }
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
        send slotOf(next), eBeginRead, (from = this, at = next);
        goto Polling;
    }
}
init-condition forall (r: Reader) :: r.next == 0;

Lemma system {
    invariant sizes: size() > 0 && maxPublished() > 0;
    invariant all_readers: forall (m: machine) :: m in readers() == (m is Reader);
    invariant a_reader: exists (r: Reader) :: r in readers();
    invariant the_sequencer: sequencer() is Sequencer && forall (s: Sequencer) :: s == sequencer();
    invariant cursors: forall (r: Reader) :: cursor(r) is Cursor;
    invariant own_cursor: forall (r: Reader, q: Reader) :: r != q ==> cursor(r) != cursor(q);
    invariant slots: forall (s: int) :: slotOf(s) is Slot;
    invariant lap: forall (s: int, t: int) :: s < t && t < s + size() ==> slotOf(s) != slotOf(t);
    invariant rest: forall (w: Writer, m: machine) :: m in w.rest ==> m is Reader;
    invariant asked: forall (w: Writer) :: w is Gating ==> w.asked is Reader;
}
// Requests go where their sender means, answers back to it
Lemma routing {
    invariant to_sequencer: forall (e: event, m: machine) :: sent e && e targets m && (e is eReadSeq || e is eClaim) ==>
        m == sequencer();
    invariant to_cursor: forall (e: event, m: machine) :: sent e && e targets m && (e is eRead || e is eWrite) ==>
        m is Cursor;
    invariant write_own: forall (e: eWrite, m: machine) :: sent e && e targets m ==> m == cursor(e.from);
    invariant to_slot: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eBeginWrite || e is eEndWrite || e is eBeginRead || e is eEndRead) ==> m is Slot;
    invariant to_writer: forall (e: event, m: machine) :: sent e && e targets m && (e is eClaimed || e is eValue) ==>
        m is Writer;
    invariant to_thread: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eWritten || e is eSlot || e is eDone) ==> m is Writer || m is Reader;
    invariant written_reader: forall (e: eWritten, m: machine) :: sent e && e targets m ==> m is Reader;
    invariant slot_reader: forall (e: eSlot, m: machine) :: sent e && e targets m ==> m is Reader;
    invariant from_writer: (forall (e: eRead) :: sent e ==> e.from is Writer) &&
        (forall (e: eReadSeq) :: sent e ==> e.from is Writer) && (forall (e: eClaim) :: sent e ==> e.from is Writer) &&
        (forall (e: eBeginWrite) :: sent e ==> e.from is Writer) &&
        (forall (e: eEndWrite) :: sent e ==> e.from is Writer);
    invariant from_reader: (forall (e: eWrite) :: sent e ==> e.from is Reader) &&
        (forall (e: eBeginRead) :: sent e ==> e.from is Reader) && (forall (e: eEndRead) :: sent e ==> e.from is Reader);
}

pure claimedOk(w: Writer): bool = exists (e: eClaimed) :: inflight e && e targets w && e.ok;
pure doneTo(m: machine): bool = exists (e: eDone) :: inflight e && e targets m;
pure grantedTo(r: Reader): bool = exists (e: eSlot) :: inflight e && e targets r && e.ok;
// One request or answer of each thread's on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant w_read_seq: forall (e: eReadSeq) :: inflight e ==> e.from is Sequencing;
    invariant w_value: forall (e: eValue, w: Writer) :: inflight e && e targets w ==> w is Sequencing || w is Gating;
    invariant w_read: forall (e: eRead) :: inflight e ==> e.from is Gating && e targets cursor(e.from.asked as Reader);
    invariant w_claim: forall (e: eClaim) :: inflight e ==> e.from is Claiming && e.at == e.from.at - 1;
    invariant w_claimed: forall (e: eClaimed, w: Writer) :: inflight e && e targets w ==> w is Claiming;
    invariant w_begin: forall (e: eBeginWrite) :: inflight e ==> e.from is Writing && e.v == e.from.at &&
        e targets slotOf(e.from.at);
    invariant w_end: forall (e: eEndWrite) :: inflight e ==> e.from is Ending && e.at == e.from.at &&
        e targets slotOf(e.from.at);
    invariant w_done: forall (e: eDone, w: Writer) :: inflight e && e targets w ==> w is Writing || w is Ending;
    invariant w_one_seq: forall (e: eReadSeq, f: eReadSeq) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant w_one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant w_one_value: forall (e: eValue, f: eValue, w: Writer) ::
        inflight e && inflight f && e targets w && f targets w ==> e == f;
    invariant w_seq_or_value: forall (e: eReadSeq, f: eValue) :: inflight e && inflight f ==> !(f targets e.from);
    invariant w_read_or_value: forall (e: eRead, f: eValue) :: inflight e && inflight f ==> !(f targets e.from);
    invariant w_one_claim: forall (e: eClaim, f: eClaim) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant w_one_claimed: forall (e: eClaimed, f: eClaimed, w: Writer) ::
        inflight e && inflight f && e targets w && f targets w ==> e == f;
    invariant w_claim_or_claimed: forall (e: eClaim, f: eClaimed) :: inflight e && inflight f ==> !(f targets e.from);
    invariant w_one_begin: forall (e: eBeginWrite, f: eBeginWrite) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant w_one_end: forall (e: eEndWrite, f: eEndWrite) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_done: forall (e: eDone, f: eDone, m: machine) ::
        inflight e && inflight f && e targets m && f targets m ==> e == f;
    invariant w_begin_or_done: forall (e: eBeginWrite, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant w_end_or_done: forall (e: eEndWrite, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_begin: forall (e: eBeginRead) :: inflight e ==> e.from is Polling && e.at == e.from.next &&
        e targets slotOf(e.from.next);
    invariant r_slot: forall (e: eSlot, r: Reader) :: inflight e && e targets r ==> r is Polling;
    invariant r_end: forall (e: eEndRead) :: inflight e ==> e.from is Ending && e targets slotOf(e.from.next);
    invariant r_done: forall (e: eDone, r: Reader) :: inflight e && e targets r ==> r is Ending;
    invariant r_write: forall (e: eWrite) :: inflight e ==> e.from is Advancing && e.v == e.from.next;
    invariant r_written: forall (e: eWritten, r: Reader) :: inflight e && e targets r ==> r is Advancing;
    invariant r_one_begin: forall (e: eBeginRead, f: eBeginRead) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant r_one_slot: forall (e: eSlot, f: eSlot, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_begin_or_slot: forall (e: eBeginRead, f: eSlot) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_one_end: forall (e: eEndRead, f: eEndRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant r_end_or_done: forall (e: eEndRead, f: eDone) :: inflight e && inflight f ==> !(f targets e.from);
    invariant r_one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant r_one_written: forall (e: eWritten, f: eWritten, r: Reader) ::
        inflight e && inflight f && e targets r && f targets r ==> e == f;
    invariant r_write_or_written: forall (e: eWrite, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
}

pure last(): int = sequencer().v;
// claimed_sequence[w], claimed and not yet published
pure claimed(w: Writer): bool = (w is Claiming && claimedOk(w)) || w is Writing ||
    (w is Ending && !doneTo(w));
// a reader past BeginRead's check of its next sequence
pure granted(r: Reader): bool = (r is Polling && grantedTo(r)) || r is Ending || r is Advancing;
pure written(r: Reader): bool = exists (e: eWritten) :: inflight e && e targets r;
Theorem Sequences {
    invariant last_nat: last() >= 0;
    invariant claimed_seq: forall (w: Writer) :: claimed(w) ==> 1 <= w.at && w.at <= last();
    invariant claims_differ: forall (w: Writer, x: Writer) :: claimed(w) && claimed(x) && w != x ==> w.at != x.at;
    invariant r_start: forall (r: Reader) :: r is Start ==> cursor(r).v == 0;
    invariant r_first: forall (r: Reader) :: !(r is Start) ==> r.next >= 1;
    invariant r_cursor: forall (r: Reader) :: !(r is Start) && !(r is Advancing && written(r)) ==>
        cursor(r).v == r.next - 1;
    invariant r_advanced: forall (r: Reader) :: r is Advancing && written(r) ==> cursor(r).v == r.next;
    invariant r_ahead: forall (r: Reader) :: r.next <= last() + 1 && cursor(r).v <= last();
    invariant r_granted: forall (r: Reader) :: granted(r) ==> r.next <= last();
    // nobody reads past a sequence claimed and not yet published
    invariant r_behind: forall (r: Reader, w: Writer) :: claimed(w) ==> cursor(r).v < w.at && r.next <= w.at &&
        (granted(r) ==> r.next < w.at);
    // BeginWrite's guard: every consumer is within a lap of a claim, as of every claim and publication
    invariant w_asked: forall (e: eValue, w: Writer) :: inflight e && e targets w && w is Gating ==>
        e.v <= cursor(w.asked as Reader).v;
    invariant gated: forall (w: Writer, r: Reader) :: w is Gating && !(r in w.rest) ==> cursor(r).v >= w.at - size();
    invariant cleared: forall (w: Writer, r: Reader) :: (w is Claiming || w is Writing || w is Ending) ==>
        cursor(r).v >= w.at - size();
    invariant pub_cleared: forall (s: Slot, r: Reader) :: cursor(r).v >= s.pub - size();
    invariant pub_slot: forall (s: Slot) :: s.pub > 0 ==> slotOf(s.pub) == s && s.pub <= last();
    invariant pub_nat: forall (s: Slot) :: s.pub >= 0;
    invariant unpublished: forall (w: Writer) :: claimed(w) ==> slotOf(w.at).pub != w.at;
}
// RingBuffer's tracking: who is in which slot
Theorem Tracking {
    invariant writers: forall (s: Slot, m: machine) :: m in s.writers ==> m is Writer && claimed(m as Writer) &&
        s == slotOf((m as Writer).at) && ((m as Writer) is Writing || (m as Writer) is Ending);
    invariant writing: forall (w: Writer) :: (w is Writing && doneTo(w)) || (w is Ending && !doneTo(w)) ==>
        w in slotOf(w.at).writers;
    invariant not_yet: forall (w: Writer) :: w is Writing && !doneTo(w) ==> !(w in slotOf(w.at).writers);
    invariant readers: forall (s: Slot, m: machine) :: m in s.readers ==> m is Reader &&
        s == slotOf((m as Reader).next) && ((m as Reader) is Ending || (m as Reader) is Polling) &&
        s.pub == (m as Reader).next;
    invariant reading: forall (r: Reader) :: (r is Polling && grantedTo(r)) || (r is Ending && !doneTo(r)) ==>
        r in slotOf(r.next).readers;
    invariant r_out: forall (r: Reader) :: (r is Ending && doneTo(r)) || r is Advancing ||
        (r is Polling && !grantedTo(r)) ==> !(r in slotOf(r.next).readers);
}
// NoDataRaces
Theorem NoDataRaces {
    invariant no_races: forall (s: Slot, r: machine, w: machine) :: !(r in s.readers && w in s.writers);
    invariant one_writer_in: forall (s: Slot, w: machine, x: machine) :: w in s.writers && x in s.writers ==> w == x;
    invariant begin_free: forall (e: eBeginWrite, m: machine) :: inflight e ==> !(m in slotOf(e.v).readers) &&
        !(m in slotOf(e.v).writers);
    invariant read_free: forall (e: eBeginRead, m: machine) :: inflight e && slotOf(e.at).pub == e.at ==>
        !(m in slotOf(e.at).writers);
}
// A slot holds what is published there, or what its writer is writing, so a consumer reads what it should
Theorem Values {
    invariant settled: forall (s: Slot) :: (forall (w: Writer) :: !(w in s.writers)) ==> s.v == s.pub;
    invariant being_written: forall (s: Slot, w: Writer) :: w in s.writers ==> s.v == w.at;
    invariant slot_read: forall (e: eSlot, r: Reader) :: inflight e && e targets r && e.ok ==> e.v == r.next;
}

// MCDisruptor_MPMC.cfg: INVARIANTS TypeOk NoDataRaces, for 2 writers, 3 readers, Size 4 and MaxPublished 10; here
// any. TypeOk is P's typing, NoDataRaces the slots' asserts too.
Proof MCDisruptor_MPMC_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Sequences, Tracking, NoDataRaces, Values using system, routing, one_at_a_time;
}

// MCDisruptor_MPMC_liveliness.cfg: the same for 2 readers, and PROPERTY Liveliness, which is PTst's spec Consumed
Proof MCDisruptor_MPMC_liveliness_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Sequences, Tracking, NoDataRaces, Values using system, routing, one_at_a_time;
}

// APDisruptor_MPMC.cfg (Apalache): INVARIANT NoDataRaces for Size 4 with no bound on what is published; here any
Proof APDisruptor_MPMC_cfg {
    prove system, routing;
    prove one_at_a_time using system, routing;
    prove Sequences, Tracking, NoDataRaces, Values using system, routing, one_at_a_time;
}
