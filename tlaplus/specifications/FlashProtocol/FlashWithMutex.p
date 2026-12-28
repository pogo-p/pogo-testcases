// FlashWithMutex.tla as P: the FLASH directory protocol. A Node machine per remote node (TLA's Proc[n]), the Home
// machine the home node: its processor's Proc[Home] (h-prefixed), the directory Dir, MemData and the request it works
// on (PendReqSrc, Collecting, FwdCmd). Each message slot is an event: UniMsg's requests (eGet, eGetX to Home; eFwdGet,
// eFwdGetX as Home forwards them to the dirty node) and replies (ePut, ePutX, eNak), InvMsg's eInv and eInvAck,
// RpMsg's eReplace, WbMsg's eWb, ShWbMsg's eShWb and eFAck, NakcMsg's eNakc. A processor's own rules (Store, PI_*)
// are an eAct it sends itself. CurrData and PrevData, history variables, are the spec Hist's, from eStore and eRound.
// P differs: Home takes a node's eGet only after the eReplace it sent before (TLA's RpMsg[src] # "RP_Replace" guard),
// and its eGetX too (one of TLA's orders): each carries how many replaces its node sent. A dirty node resets FwdCmd in
// TLA, Home as the answer comes. PendReqCmd and FwdSrc, written and never read, are left out; DATA is {0, 1}.

enum Cache { CACHE_I, CACHE_S, CACHE_E }
enum Cmd { NODE_None, NODE_Get, NODE_GetX }
enum Uni { UNI_None, UNI_Get, UNI_GetX }

event eAct;                                       // a processor's own rule
event eGet: (src: machine, rp: int);              // rp: replaces src sent before it
event eGetX: (src: machine, rp: int);
event eFwdGet: (src: machine);
event eFwdGetX: (src: machine);
event ePut: (val: int);
event ePutX: (val: int);
event eNak;
event eInv;
event eInvAck: (src: machine);
event eReplace: (src: machine);
event eWb: (src: machine, val: int);
event eShWb: (src: machine, val: int);
event eFAck: (src: machine);
event eNakc;
event eStore: (val: int);                        // CurrData' = val
event eRound;                                     // an invalidation round opens: PrevData' = CurrData
event eCache: (n: machine, cmd: Cmd, st: Cache, val: int); // a processor after a step, for PTst
event eHome: (pending: bool, dirty: bool, collecting: bool, mem: int); // the directory after a step, for PTst

pure home(): machine;
pure acts(): int; // how many of its own rules a processor runs: any number, a few in PTst
init-condition home() is Home;
init-condition forall (h1: Home, h2: Home) :: h1 == h2;

machine Node {
    var cmd: Cmd;
    var marked: bool; // InvMarked
    var cache: Cache;
    var val: int;
    var rps: int;     // replaces sent
    var steps: int;   // eActs taken

    start state Start {
        entry {
            send this, eAct;
            goto Run;
        }
    }
    state Run {
        on eAct do {
            if (cmd == NODE_None && cache == CACHE_I) { // PI_Remote
                if ($) {
                    cmd = NODE_Get;
                    Show();
                    send home(), eGet, (src = this, rp = rps);
                } else if ($) {
                    cmd = NODE_GetX;
                    Show();
                    send home(), eGetX, (src = this, rp = rps);
                }
            } else if (cmd == NODE_None && cache == CACHE_S) {
                if ($) { // PI_Remote_Replace
                    cache = CACHE_I;
                    rps = rps + 1;
                    Show();
                    send home(), eReplace, (src = this,);
                }
            } else if (cache == CACHE_E) {
                if ($) { // Store
                    val = choose(2);
                    announce eStore, (val = val,);
                    Show();
                } else if (cmd == NODE_None && $) { // PI_Remote_PutX
                    cache = CACHE_I;
                    Show();
                    send home(), eWb, (src = this, val = val);
                }
            }
            steps = steps + 1;
            if (steps < acts()) {
                send this, eAct;
            }
        }
        on eNak do { // NI_Nak
            cmd = NODE_None;
            marked = false;
            Show();
        }
        on ePut do (m: (val: int)) { // NI_Remote_Put
            cmd = NODE_None;
            if (!marked) {
                cache = CACHE_S;
                val = m.val;
            }
            marked = false;
            Show();
        }
        on ePutX do (m: (val: int)) { // NI_Remote_PutX
            cmd = NODE_None;
            marked = false;
            cache = CACHE_E;
            val = m.val;
            Show();
        }
        on eInv do { // NI_Inv
            cache = CACHE_I;
            if (cmd == NODE_Get) {
                marked = true;
            }
            Show();
            send home(), eInvAck, (src = this,);
        }
        on eFwdGet do (m: (src: machine)) {
            if (cache != CACHE_E) { // NI_Remote_Nak
                send m.src, eNak;
                send home(), eNakc;
            } else { // NI_Remote_Get_Put
                cache = CACHE_S;
                Show();
                send m.src, ePut, (val = val,);
                if (m.src != home()) {
                    send home(), eShWb, (src = m.src, val = val);
                }
            }
        }
        on eFwdGetX do (m: (src: machine)) {
            if (cache != CACHE_E) { // NI_Remote_Nak
                send m.src, eNak;
                send home(), eNakc;
            } else { // NI_Remote_GetX_PutX
                cache = CACHE_I;
                Show();
                send m.src, ePutX, (val = val,);
                if (m.src != home()) {
                    send home(), eFAck, (src = m.src,);
                }
            }
        }
    }
    fun Show() {
        announce eCache, (n = this, cmd = cmd, st = cache, val = val);
    }
}

machine Home {
    var hCmd: Cmd;
    var hMarked: bool;
    var hCache: Cache;
    var hData: int;
    var pending: bool;
    var local: bool;
    var dirty: bool;
    var headVld: bool;
    var headPtr: machine;
    var shrVld: bool;
    var shrSet: set[machine];
    var invSet: set[machine];
    var mem: int;
    var pendReqSrc: machine;
    var collecting: bool;
    var fwdCmd: Uni;
    var rpSeen: map[machine, int]; // replaces received, per node
    var steps: int;                // eActs taken

    start state Start {
        entry {
            send this, eAct;
            goto Run;
        }
    }
    state Run {
        on eAct do {
            var inv: set[machine];
            if (hCache == CACHE_E && $) { // Store
                hData = choose(2);
                announce eStore, (val = hData,);
                Show();
            } else if (hCmd == NODE_None && hCache == CACHE_E && $) { // PI_Local_PutX
                hCache = CACHE_I;
                dirty = false;
                if (!pending) {
                    local = false;
                }
                mem = hData;
                Show();
            } else if (hCmd == NODE_None && hCache == CACHE_S && $) { // PI_Local_Replace
                local = false;
                hCache = CACHE_I;
                Show();
            } else if (hCmd == NODE_None && hCache == CACHE_I && !pending && $) {
                if (dirty) { // PI_Local_Get_Get
                    hCmd = NODE_Get;
                    Forward(this, UNI_Get);
                } else { // PI_Local_Get_Put
                    local = true;
                    if (!hMarked) {
                        hCache = CACHE_S;
                        hData = mem;
                    }
                    hMarked = false;
                    Show();
                }
            } else if (hCmd == NODE_None && hCache != CACHE_E && !pending && $) {
                if (dirty) { // PI_Local_GetX_GetX
                    hCmd = NODE_GetX;
                    Forward(this, UNI_GetX);
                } else { // PI_Local_GetX_PutX
                    hMarked = false;
                    hCache = CACHE_E;
                    hData = mem;
                    if (headVld) { // _Inv
                        inv = Invalidate(this);
                        pending = true;
                        headVld = false;
                        headPtr = default(machine);
                        pendReqSrc = this;
                    }
                    local = true;
                    dirty = true;
                    Show();
                    if (collecting) {
                        SendInv(inv);
                    }
                }
            }
            steps = steps + 1;
            if (steps < acts()) {
                send this, eAct;
            }
        }
        on eGet do (m: (src: machine, rp: int)) {
            if (Replacing(m.src, m.rp)) {
                send this, eGet, m;
            } else if (pending || dirty && local && hCache != CACHE_E || dirty && !local && headPtr == m.src) {
                send m.src, eNak; // NI_Local_Get_Nak
            } else if (dirty && !local) { // NI_Local_Get_Get
                Forward(m.src, UNI_Get);
            } else if (dirty) { // NI_Local_Get_Put, from Home's exclusive copy
                dirty = false;
                headVld = true;
                headPtr = m.src;
                mem = hData;
                hCache = CACHE_S;
                Show();
                send m.src, ePut, (val = hData,);
            } else { // NI_Local_Get_Put, from memory
                if (headVld) {
                    shrVld = true;
                    shrSet += (m.src);
                    invSet = shrSet;
                } else {
                    headVld = true;
                    headPtr = m.src;
                }
                Show();
                send m.src, ePut, (val = mem,);
            }
        }
        on eGetX do (m: (src: machine, rp: int)) {
            var v: int;
            var inv: set[machine];
            if (Replacing(m.src, m.rp)) {
                send this, eGetX, m;
            } else if (pending || dirty && local && hCache != CACHE_E || dirty && !local && headPtr == m.src) {
                send m.src, eNak; // NI_Local_GetX_Nak
            } else if (dirty && !local) { // NI_Local_GetX_GetX
                Forward(m.src, UNI_GetX);
            } else if (dirty) { // NI_Local_GetX_PutX_Dirty
                v = hData;
                hCache = CACHE_I;
                Grant(m.src);
                Show();
                send m.src, ePutX, (val = v,);
            } else if (!headVld || headPtr == m.src && OnlySharer(m.src)) { // NI_Local_GetX_PutX_Grant
                InvalidateHome();
                Grant(m.src);
                Show();
                send m.src, ePutX, (val = mem,);
            } else { // NI_Local_GetX_PutX_Inv
                if (local) {
                    InvalidateHome();
                }
                inv = Invalidate(m.src);
                pending = true;
                local = false;
                dirty = true;
                headVld = true;
                headPtr = m.src;
                pendReqSrc = m.src;
                Show();
                SendInv(inv);
                send m.src, ePutX, (val = mem,);
            }
        }
        on ePut do (m: (val: int)) { // NI_Local_Put
            pending = false;
            dirty = false;
            local = true;
            mem = m.val;
            hCmd = NODE_None;
            if (!hMarked) {
                hCache = CACHE_S;
                hData = m.val;
            }
            hMarked = false;
            fwdCmd = UNI_None;
            Show();
        }
        on ePutX do (m: (val: int)) { // NI_Local_PutXAcksDone
            pending = false;
            local = true;
            headVld = false;
            headPtr = default(machine);
            hCmd = NODE_None;
            hMarked = false;
            hCache = CACHE_E;
            hData = m.val;
            fwdCmd = UNI_None;
            Show();
        }
        on eNak do { // NI_Nak, of Home's own request
            hCmd = NODE_None;
            hMarked = false;
            Show();
        }
        on eInvAck do (m: (src: machine)) { // NI_InvAck
            invSet -= (m.src);
            if (sizeof(invSet) == 0) { // _Last
                pending = false;
                if (local && !dirty) {
                    local = false;
                }
                collecting = false;
            }
            Show();
        }
        on eWb do (m: (src: machine, val: int)) { // NI_Wb
            dirty = false;
            headVld = false;
            headPtr = default(machine);
            mem = m.val;
            Show();
        }
        on eFAck do (m: (src: machine)) { // NI_FAck
            pending = false;
            if (dirty) {
                headPtr = m.src;
            }
            fwdCmd = UNI_None;
            Show();
        }
        on eShWb do (m: (src: machine, val: int)) { // NI_ShWb
            pending = false;
            dirty = false;
            shrVld = true;
            shrSet += (m.src);
            invSet = shrSet;
            mem = m.val;
            fwdCmd = UNI_None;
            Show();
        }
        on eNakc do { // NI_Nak_Clear
            pending = false;
            fwdCmd = UNI_None;
            Show();
        }
        on eReplace do (m: (src: machine)) { // NI_Replace
            if (m.src in rpSeen) {
                rpSeen[m.src] = rpSeen[m.src] + 1;
            } else {
                rpSeen[m.src] = 1;
            }
            if (shrVld) {
                shrSet -= (m.src);
                invSet -= (m.src);
            }
        }
    }

    // A replace src sent before its request (rp of them) is still on its way
    fun Replacing(src: machine, rp: int): bool {
        return !(src in rpSeen) && rp > 0 || src in rpSeen && rpSeen[src] < rp;
    }
    // The dirty node gets src's request, which Home now works on
    fun Forward(src: machine, c: Uni) {
        var head: machine;
        head = headPtr;
        pending = true;
        if (head != this) {
            fwdCmd = c;
        }
        pendReqSrc = src;
        collecting = false;
        Show();
        if (c == UNI_Get) {
            send head, eFwdGet, (src = src,);
        } else {
            send head, eFwdGetX, (src = src,);
        }
    }
    // src has the line alone: the directory points at it
    fun Grant(src: machine) {
        local = false;
        dirty = true;
        headVld = true;
        headPtr = src;
        shrVld = false;
        shrSet = default(set[machine]);
        invSet = default(set[machine]);
    }
    // ProcHomeInvalid, or ProcHomeInvalidMarked where Home has the line: a Get of its own in flight is marked
    fun InvalidateHome() {
        hCache = CACHE_I;
        if (local && hCmd == NODE_Get) {
            hMarked = true;
        }
    }
    // shrSet is within {src}
    fun OnlySharer(src: machine): bool {
        var p: machine;
        var only: bool;
        only = true;
        foreach (p in shrSet)
            invariant only == forall (q: machine) :: q in visited ==> q == src;
        {
            if (p != src) {
                only = false;
            }
        }
        return only;
    }
    // InvNodes({Home, but}): the sharers and the head, less Home and but; an invalidation round opens for them
    fun Invalidate(but: machine): set[machine] {
        var inv: set[machine];
        if (shrVld) {
            inv = shrSet;
        }
        if (headVld) {
            inv += (headPtr);
        }
        inv -= (this);
        inv -= (but);
        invSet = inv;
        shrVld = false;
        shrSet = default(set[machine]);
        collecting = true;
        announce eRound;
        return inv;
    }
    fun SendInv(inv: set[machine]) {
        var p: machine;
        foreach (p in inv)
            invariant inv == invSet && collecting && pending;
            invariant forall new (e: event) :: e is eInv;
            invariant forall new (e: eInv) :: forall (n: machine) :: e targets n ==> n in visited;
            invariant forall (q: machine) :: q in visited ==> exists new (e: eInv) :: e targets q;
            invariant forall new (e: eInv) :: forall (f: eInv, q: machine) :: inflight f && e targets q &&
                f targets q ==> e == f;
        {
            send p, eInv;
        }
    }
    fun Show() {
        announce eCache, (n = this, cmd = hCmd, st = hCache, val = hData);
        announce eHome, (pending = pending, dirty = dirty, collecting = collecting, mem = mem);
    }
}

// CurrData, the value last written, and PrevData, CurrData as the open invalidation round began
spec Hist observes eStore, eRound {
    var curr: int;
    var prev: int;
    start state Watching {
        on eStore do (m: (val: int)) { curr = m.val; }
        on eRound do { prev = curr; }
    }
}

init-condition forall (n: Node) :: n.cmd == NODE_None && !n.marked && n.cache == CACHE_I && n.val == 0 && n.rps == 0;
init-condition forall (h: Home) :: h.hCmd == NODE_None && !h.hMarked && h.hCache == CACHE_I && h.hData == 0 &&
    !h.pending && !h.local && !h.dirty && !h.headVld && h.headPtr == default(machine) && !h.shrVld &&
    h.shrSet == default(set[machine]) && h.invSet == default(set[machine]) && h.mem == 0 &&
    h.pendReqSrc == default(machine) && !h.collecting && h.fwdCmd == UNI_None && h.rpSeen == default(map[machine, int]);
init-condition Hist.curr == 0 && Hist.prev == 0;

// The directory lists n as a holder of the line
pure recorded(h: Home, n: machine): bool = h.headVld && h.headPtr == n || h.shrVld && n in h.shrSet;
// v is the value a shared copy holds: PrevData during an invalidation round, else CurrData
pure fresh(h: Home, v: int): bool = h.collecting && v == Hist.prev || !h.collecting && v == Hist.curr;
// Home has seen every replace n sent
pure caughtUp(h: Home, n: Node): bool = (n in h.rpSeen ==> h.rpSeen[n] == n.rps) && (!(n in h.rpSeen) ==> n.rps == 0);
// No node holds a shared copy or has one on its way
pure NoSharers(): bool = (forall (n: Node) :: n.cache != CACHE_S) &&
    (forall (p: ePut, n: Node) :: inflight p && p targets n ==> n.marked);

Lemma setup {
    invariant home_is: home() is Home;
    invariant one_home: forall (h1: Home, h2: Home) :: h1 == h2;
}
// Who sends what to whom
Lemma routing {
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Node || m is Home;
    invariant get_to: forall (e: eGet) :: sent e ==> e targets home() && e.src is Node;
    invariant getx_to: forall (e: eGetX) :: sent e ==> e targets home() && e.src is Node;
    invariant ack_to: forall (e: eInvAck) :: sent e ==> e targets home() && e.src is Node;
    invariant rp_to: forall (e: eReplace) :: sent e ==> e targets home() && e.src is Node;
    invariant wb_to: forall (e: eWb) :: sent e ==> e targets home() && e.src is Node;
    invariant shwb_to: forall (e: eShWb) :: sent e ==> e targets home() && e.src is Node;
    invariant fack_to: forall (e: eFAck) :: sent e ==> e targets home() && e.src is Node;
    invariant nakc_to: forall (e: eNakc) :: sent e ==> e targets home();
    invariant fwd_to: forall (e: eFwdGet, m: machine) :: sent e && e targets m ==> m is Node && e.src != m &&
        (e.src is Node || e.src is Home);
    invariant fwdx_to: forall (e: eFwdGetX, m: machine) :: sent e && e targets m ==> m is Node && e.src != m &&
        (e.src is Node || e.src is Home);
    invariant inv_to: forall (e: eInv, m: machine) :: sent e && e targets m ==> m is Node;
    invariant put_to: forall (e: ePut, m: machine) :: sent e && e targets m ==> m is Node || m is Home;
    invariant putx_to: forall (e: ePutX, m: machine) :: sent e && e targets m ==> m is Node || m is Home;
    invariant nak_to: forall (e: eNak, m: machine) :: sent e && e targets m ==> m is Node || m is Home;
    invariant dir_kinds: forall (h: Home, m: machine) :: (m in h.shrSet ==> m is Node) && (m in h.invSet ==> m is Node);
    invariant head_kind: forall (h: Home) :: h.headVld ==> h.headPtr is Node;
    invariant shr_vld: forall (h: Home) :: !h.shrVld ==> h.shrSet == default(set[machine]);
    invariant shr_head: forall (h: Home) :: h.shrVld ==> h.headVld;
}
// A node has one request out at a time: a get or getx to Home, forwarded, or its answer
Lemma requests {
    invariant idle: forall (n: Node) :: n.cmd == NODE_None ==> !n.marked &&
        (forall (e: eGet) :: inflight e ==> e.src != n) && (forall (e: eGetX) :: inflight e ==> e.src != n) &&
        (forall (e: eFwdGet) :: inflight e ==> e.src != n) && (forall (e: eFwdGetX) :: inflight e ==> e.src != n) &&
        (forall (e: ePut) :: inflight e ==> !(e targets n)) && (forall (e: ePutX) :: inflight e ==> !(e targets n)) &&
        (forall (e: eNak) :: inflight e ==> !(e targets n));
    invariant getting: forall (n: Node) :: n.cmd == NODE_Get ==> n.cache == CACHE_I &&
        (forall (e: eGetX) :: inflight e ==> e.src != n) && (forall (e: eFwdGetX) :: inflight e ==> e.src != n) &&
        (forall (e: ePutX) :: inflight e ==> !(e targets n));
    invariant getting_x: forall (n: Node) :: n.cmd == NODE_GetX ==> !n.marked && n.cache == CACHE_I &&
        (forall (e: eGet) :: inflight e ==> e.src != n) && (forall (e: eFwdGet) :: inflight e ==> e.src != n) &&
        (forall (e: ePut) :: inflight e ==> !(e targets n));
    invariant get_one: forall (e1: eGet, e2: eGet) :: inflight e1 && inflight e2 && e1.src == e2.src ==> e1 == e2;
    invariant getx_one: forall (e1: eGetX, e2: eGetX) :: inflight e1 && inflight e2 && e1.src == e2.src ==> e1 == e2;
    invariant fwd_one: forall (e1: eFwdGet, e2: eFwdGet) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant fwdx_one: forall (e1: eFwdGetX, e2: eFwdGetX) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant put_one: forall (e1: ePut, e2: ePut, m: machine) :: inflight e1 && inflight e2 && e1 targets m &&
        e2 targets m ==> e1 == e2;
    invariant nak_one: forall (e1: eNak, e2: eNak, m: machine) :: inflight e1 && inflight e2 && e1 targets m &&
        e2 targets m ==> e1 == e2;
    invariant get_alone: forall (e: eGet) :: inflight e ==> (forall (f: eFwdGet) :: inflight f ==> f.src != e.src) &&
        (forall (p: ePut) :: inflight p ==> !(p targets e.src)) &&
        (forall (k: eNak) :: inflight k ==> !(k targets e.src));
    invariant getx_alone: forall (e: eGetX) :: inflight e ==> (forall (f: eFwdGetX) :: inflight f ==> f.src != e.src) &&
        (forall (p: ePutX) :: inflight p ==> !(p targets e.src)) &&
        (forall (k: eNak) :: inflight k ==> !(k targets e.src));
    invariant fwd_alone: forall (f: eFwdGet) :: inflight f ==>
        (forall (p: ePut) :: inflight p ==> !(p targets f.src)) &&
        (forall (k: eNak) :: inflight k ==> !(k targets f.src));
    invariant fwdx_alone: forall (f: eFwdGetX) :: inflight f ==>
        (forall (p: ePutX) :: inflight p ==> !(p targets f.src)) &&
        (forall (k: eNak) :: inflight k ==> !(k targets f.src));
    invariant put_nak: forall (p: ePut, k: eNak, m: machine) :: inflight p && inflight k && p targets m ==>
        !(k targets m);
    invariant putx_nak: forall (p: ePutX, k: eNak, m: machine) :: inflight p && inflight k && p targets m ==>
        !(k targets m);
    invariant marked: forall (n: Node) :: n.marked ==> n.cmd == NODE_Get;
    // Home's own: hCmd says which is out
    invariant h_idle: forall (h: Home) :: h.hCmd == NODE_None ==> !h.hMarked &&
        (forall (e: eFwdGet) :: inflight e ==> e.src != h) && (forall (e: eFwdGetX) :: inflight e ==> e.src != h) &&
        (forall (e: ePut) :: inflight e ==> !(e targets h)) && (forall (e: ePutX) :: inflight e ==> !(e targets h)) &&
        (forall (e: eNak) :: inflight e ==> !(e targets h));
    invariant h_getting: forall (h: Home) :: h.hCmd == NODE_Get ==> h.hCache == CACHE_I &&
        (forall (e: eFwdGetX) :: inflight e ==> e.src != h) && (forall (e: ePutX) :: inflight e ==> !(e targets h));
    invariant h_getting_x: forall (h: Home) :: h.hCmd == NODE_GetX ==> !h.hMarked && h.hCache != CACHE_E &&
        (forall (e: eFwdGet) :: inflight e ==> e.src != h) && (forall (e: ePut) :: inflight e ==> !(e targets h));
}
// Replaces: a node has one on its way at most, and Home takes its requests only after it; Home has counted the rest
Lemma replaces {
    invariant rp_one: forall (e1: eReplace, e2: eReplace) :: inflight e1 && inflight e2 && e1.src == e2.src ==>
        e1 == e2;
    invariant rp_count: forall (h: Home, n: Node) :: 0 <= n.rps &&
        (n in h.rpSeen ==> 0 < h.rpSeen[n] && h.rpSeen[n] <= n.rps) && (!(n in h.rpSeen) ==> n.rps <= 1);
    invariant rp_flight: forall (h: Home, e: eReplace, n: Node) :: inflight e && e.src == n ==>
        (n in h.rpSeen ==> h.rpSeen[n] == n.rps - 1) && (!(n in h.rpSeen) ==> n.rps == 1);
    invariant rp_waits: forall (e: eReplace, n: Node) :: inflight e && e.src == n ==> n.cache == CACHE_I &&
        (forall (f: eFwdGet) :: inflight f ==> f.src != n) && (forall (f: eFwdGetX) :: inflight f ==> f.src != n) &&
        (forall (p: ePut) :: inflight p ==> !(p targets n)) && (forall (p: ePutX) :: inflight p ==> !(p targets n)) &&
        (forall (k: eNak) :: inflight k ==> !(k targets n));
    invariant rp_held: forall (h: Home, n: Node) :: n.cache != CACHE_I ==> caughtUp(h, n);
    invariant rp_answered: forall (h: Home, n: Node) :: ((exists (f: eFwdGet) :: inflight f && f.src == n) ||
        (exists (f: eFwdGetX) :: inflight f && f.src == n) || (exists (p: ePut) :: inflight p && p targets n) ||
        (exists (p: ePutX) :: inflight p && p targets n) || (exists (k: eNak) :: inflight k && k targets n)) ==>
        caughtUp(h, n);
    invariant get_rp: forall (e: eGet, n: Node) :: inflight e && e.src == n ==> e.rp == n.rps;
    invariant getx_rp: forall (e: eGetX, n: Node) :: inflight e && e.src == n ==> e.rp == n.rps;
}
// Home works on one request at a time: a forward, or the answer that ends it, or an invalidation round
Lemma busy {
    invariant fwd_busy: forall (h: Home, f: eFwdGet) :: inflight f ==> h.pending && !h.collecting && !h.local &&
        h.pendReqSrc == f.src && h.fwdCmd == UNI_Get;
    invariant fwdx_busy: forall (h: Home, f: eFwdGetX) :: inflight f ==> h.pending && !h.collecting && !h.local &&
        h.pendReqSrc == f.src && h.fwdCmd == UNI_GetX;
    invariant nakc_busy: forall (h: Home, e: eNakc) :: inflight e ==> h.pending && !h.collecting;
    invariant shwb_busy: forall (h: Home, e: eShWb) :: inflight e ==> h.pending && !h.collecting &&
        h.pendReqSrc == e.src;
    invariant fack_busy: forall (h: Home, e: eFAck) :: inflight e ==> h.pending && !h.collecting &&
        h.pendReqSrc == e.src;
    invariant puth_busy: forall (h: Home, e: ePut) :: inflight e && e targets h ==> h.pending && !h.collecting &&
        h.pendReqSrc == h && h.hCmd == NODE_Get;
    invariant putxh_busy: forall (h: Home, e: ePutX) :: inflight e && e targets h ==> h.pending && !h.collecting &&
        h.pendReqSrc == h && h.hCmd == NODE_GetX;
    invariant nakc_one: forall (e1: eNakc, e2: eNakc) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant fwd_excl: forall (f: eFwdGet) :: inflight f ==> (forall (g: eFwdGetX) :: !inflight g) &&
        (forall (e: eNakc) :: !inflight e) && (forall (e: eShWb) :: !inflight e) &&
        (forall (e: eFAck) :: !inflight e) && (forall (h: Home, e: ePut) :: inflight e ==> !(e targets h)) &&
        (forall (h: Home, e: ePutX) :: inflight e ==> !(e targets h));
    invariant fwdx_excl: forall (f: eFwdGetX) :: inflight f ==> (forall (e: eNakc) :: !inflight e) &&
        (forall (e: eShWb) :: !inflight e) && (forall (e: eFAck) :: !inflight e) &&
        (forall (h: Home, e: ePut) :: inflight e ==> !(e targets h)) &&
        (forall (h: Home, e: ePutX) :: inflight e ==> !(e targets h));
    invariant nakc_excl: forall (k: eNakc) :: inflight k ==> (forall (e: eShWb) :: !inflight e) &&
        (forall (e: eFAck) :: !inflight e) && (forall (h: Home, e: ePut) :: inflight e ==> !(e targets h)) &&
        (forall (h: Home, e: ePutX) :: inflight e ==> !(e targets h));
    invariant shwb_excl: forall (s: eShWb) :: inflight s ==> (forall (e: eFAck) :: !inflight e) &&
        (forall (h: Home, e: ePut) :: inflight e ==> !(e targets h)) &&
        (forall (h: Home, e: ePutX) :: inflight e ==> !(e targets h));
    invariant fack_excl: forall (s: eFAck) :: inflight s ==>
        (forall (h: Home, e: ePut) :: inflight e ==> !(e targets h)) &&
        (forall (h: Home, e: ePutX) :: inflight e ==> !(e targets h));
    invariant puth_excl: forall (h: Home, p: ePut, e: ePutX) :: inflight p && p targets h && inflight e ==>
        !(e targets h);
    invariant fack_one: forall (e1: eFAck, e2: eFAck) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant collecting: forall (h: Home) :: h.collecting ==> h.pending && !h.shrVld;
}
// The invalidation round: each node still to ack has its eInv or its eInvAck on the way, one of them
Lemma round {
    invariant inv_round: forall (h: Home, e: eInv, n: Node) :: inflight e && e targets n ==> h.collecting &&
        n in h.invSet && forall (a: eInvAck) :: inflight a ==> a.src != n;
    invariant ack_round: forall (h: Home, a: eInvAck, n: Node) :: inflight a && a.src == n ==> h.collecting &&
        n in h.invSet && n.cache != CACHE_S && (forall (p: ePut) :: inflight p && p targets n ==> n.marked);
    invariant inv_one: forall (e1: eInv, e2: eInv, n: Node) :: inflight e1 && inflight e2 && e1 targets n &&
        e2 targets n ==> e1 == e2;
    invariant ack_one: forall (a1: eInvAck, a2: eInvAck) :: inflight a1 && inflight a2 && a1.src == a2.src ==> a1 == a2;
    invariant inv_set: forall (h: Home, n: Node) :: h.collecting && n in h.invSet ==>
        (exists (e: eInv) :: inflight e && e targets n) || (exists (a: eInvAck) :: inflight a && a.src == n);
    invariant quiet: forall (h: Home) :: !h.collecting ==> h.invSet == default(set[machine]) || h.shrVld;
    // Lemma_4's rest: grants in flight are to the request Home works on
    invariant round_putx: forall (h: Home, e: ePutX) :: inflight e && h.collecting ==> e targets h.pendReqSrc;
}
// The line's one exclusive copy: an E holder, a grant (ePutX), a writeback (eWb, eShWb) or Home's own answer (ePut)
Lemma owner {
    invariant e_one: forall (n1: Node, n2: Node) :: n1.cache == CACHE_E && n2.cache == CACHE_E ==> n1 == n2;
    invariant e_node: forall (h: Home, n: Node) :: n.cache == CACHE_E ==> h.hCache != CACHE_E && h.dirty && !h.local &&
        !h.shrVld;
    invariant e_home: forall (h: Home) :: h.hCache == CACHE_E ==> h.dirty && h.local;
    invariant dirty_local: forall (h: Home) :: h.dirty && h.local ==> h.hCache == CACHE_E;
    invariant dirty_head: forall (h: Home) :: h.dirty && !h.local ==> h.headVld;
    invariant putx_one: forall (e1: ePutX, e2: ePutX) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant putx_alone: forall (h: Home, e: ePutX) :: inflight e ==> h.dirty && h.hCache != CACHE_E && !h.shrVld &&
        (forall (n: Node) :: n.cache != CACHE_E);
    invariant wb_one: forall (e1: eWb, e2: eWb) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant wb_alone: forall (h: Home, e: eWb) :: inflight e ==> h.dirty && !h.local && h.hCache != CACHE_E &&
        (forall (n: Node) :: n.cache != CACHE_E) && (forall (x: ePutX) :: !inflight x) && !h.shrVld &&
        (h.collecting || NoSharers());
    invariant shwb_one: forall (e1: eShWb, e2: eShWb) :: inflight e1 && inflight e2 ==> e1 == e2;
    invariant shwb_alone: forall (h: Home, e: eShWb) :: inflight e ==> h.dirty && !h.local && h.hCache != CACHE_E &&
        (forall (n: Node) :: n.cache != CACHE_E) && (forall (x: ePutX) :: !inflight x) &&
        (forall (w: eWb) :: !inflight w);
    invariant puth_alone: forall (h: Home, e: ePut) :: inflight e && e targets h ==> h.dirty && !h.local &&
        h.hCache != CACHE_E && (forall (n: Node) :: n.cache != CACHE_E) && (forall (x: ePutX) :: !inflight x) &&
        (forall (w: eWb) :: !inflight w);
    invariant fack_owner: forall (e: eFAck) :: inflight e ==> NoSharers();
    invariant fwd_head: forall (h: Home, f: eFwdGet, n: Node) :: inflight f && f targets n && n.cache == CACHE_E ==>
        h.headVld && h.headPtr == n;
    invariant fwd_putx: forall (h: Home, f: eFwdGet, p: ePutX, n: Node) :: inflight f && f targets n && inflight p &&
        p targets n ==> h.headVld && h.headPtr == n;
}
// The values: the exclusive copy is CurrData, so is memory while no one holds the line
Lemma copies {
    invariant v_node: forall (n: Node) :: n.cache == CACHE_E ==> n.val == Hist.curr;
    invariant v_home: forall (h: Home) :: h.hCache == CACHE_E ==> h.hData == Hist.curr;
    invariant v_putx: forall (e: ePutX) :: inflight e ==> e.val == Hist.curr;
    invariant v_wb: forall (e: eWb) :: inflight e ==> e.val == Hist.curr;
    invariant v_shwb: forall (e: eShWb) :: inflight e ==> e.val == Hist.curr;
    invariant v_puth: forall (h: Home, e: ePut) :: inflight e && e targets h ==> e.val == Hist.curr;
    invariant v_mem: forall (h: Home) :: !h.dirty ==> h.mem == Hist.curr;
}
// Shared copies: listed by the directory (or on the way to be, by eShWb) and current outside a round; during one,
// still to be invalidated and PrevData
Lemma sharers {
    invariant s_home: forall (h: Home) :: h.hCache == CACHE_S ==> h.local && !h.dirty && !h.collecting &&
        h.hData == Hist.curr;
    invariant s_val: forall (h: Home, n: Node) :: n.cache == CACHE_S ==> fresh(h, n.val);
    invariant put_val: forall (h: Home, e: ePut, n: Node) :: inflight e && e targets n && !n.marked ==> fresh(h, e.val);
    invariant s_alone: forall (h: Home, n: Node) :: n.cache == CACHE_S && !h.collecting ==> h.hCache != CACHE_E &&
        (forall (m: Node) :: m.cache != CACHE_E) && (forall (x: ePutX) :: !inflight x);
    invariant put_alone: forall (h: Home, e: ePut, n: Node) :: inflight e && e targets n && !n.marked &&
        !h.collecting ==> h.hCache != CACHE_E && (forall (m: Node) :: m.cache != CACHE_E) &&
        (forall (x: ePutX) :: !inflight x);
    invariant s_rec: forall (h: Home, n: Node) :: n.cache == CACHE_S && !h.collecting ==> recorded(h, n) ||
        exists (s: eShWb) :: inflight s && s.src == n;
    invariant put_rec: forall (h: Home, e: ePut, n: Node) :: inflight e && e targets n && !n.marked && !h.collecting ==>
        recorded(h, n) || exists (s: eShWb) :: inflight s && s.src == n;
    invariant s_round: forall (h: Home, n: Node) :: n.cache == CACHE_S && h.collecting ==> n in h.invSet &&
        forall (a: eInvAck) :: inflight a ==> a.src != n;
    invariant put_round: forall (h: Home, e: ePut, n: Node) :: inflight e && e targets n && !n.marked &&
        h.collecting ==> n in h.invSet && forall (a: eInvAck) :: inflight a ==> a.src != n;
}
// CacheStateProp: one exclusive copy at most; Lemma_5 and CacheDataProp: copies hold the values they should;
// MemDataProp: memory is current while no one holds the line dirty
Theorem Coherence {
    invariant cache_state: forall (n1: Node, n2: Node, h: Home) :: (n1 != n2 ==> !(n1.cache == CACHE_E &&
        n2.cache == CACHE_E)) && !(n1.cache == CACHE_E && h.hCache == CACHE_E);
    invariant cache_data: forall (n: Node, h: Home) :: (n.cache == CACHE_E ==> n.val == Hist.curr) &&
        (n.cache == CACHE_S ==> fresh(h, n.val)) && (h.hCache == CACHE_E ==> h.hData == Hist.curr) &&
        (h.hCache == CACHE_S ==> fresh(h, h.hData));
    invariant mem_data: forall (h: Home) :: !h.dirty ==> h.mem == Hist.curr;
}
// Lemma_1: an exclusive copy is unique, and no grant or writeback is on its way that could make another
Theorem Lemma_1 {
    invariant lemma_1: forall (h: Home, n: Node) :: n.cache == CACHE_E || h.hCache == CACHE_E ==> h.dirty &&
        (forall (w: eWb) :: !inflight w) && (forall (s: eShWb) :: !inflight s) && (forall (x: ePutX) :: !inflight x) &&
        (forall (p: ePut) :: inflight p ==> !(p targets h));
}
// Lemma_2, Lemma_3: a request forwarded to a third node is the one Home works on
Theorem Lemma_2_3 {
    invariant lemma_2: forall (h: Home, f: eFwdGet) :: inflight f ==> h.pending && !h.local && h.pendReqSrc == f.src &&
        h.fwdCmd == UNI_Get;
    invariant lemma_3: forall (h: Home, f: eFwdGetX) :: inflight f ==> h.pending && !h.local && h.pendReqSrc == f.src &&
        h.fwdCmd == UNI_GetX;
}
// Lemma_4: an ack on its way means a round is open, no nak or shared writeback is, nothing is forwarded, and a grant
// on its way is to the request Home works on
Theorem Lemma_4 {
    invariant lemma_4: forall (h: Home, a: eInvAck) :: inflight a ==> h.pending && h.collecting &&
        (forall (k: eNakc) :: !inflight k) && (forall (s: eShWb) :: !inflight s) &&
        (forall (f: eFwdGet) :: !inflight f) && (forall (f: eFwdGetX) :: !inflight f) &&
        (forall (x: ePutX) :: inflight x ==> x targets h.pendReqSrc);
}
// MCFlashWithMutex.cfg, APFlashWithMutex.cfg: INVARIANTS TypeOK (P's typing and routing), CacheStateProp,
// CacheDataProp, MemDataProp, Lemma_1 to Lemma_5 (Lemma_5 is in CacheDataProp), two nodes; the proof is for any number
Proof MCFlashWithMutex_cfg {
    prove setup, routing, requests, replaces, busy, round, owner, copies, sharers, Coherence, Lemma_1, Lemma_2_3,
        Lemma_4;
}
Proof APFlashWithMutex_cfg {
    prove setup, routing, requests, replaces, busy, round, owner, copies, sharers, Coherence, Lemma_1, Lemma_2_3,
        Lemma_4;
}
// MCFlashWithMutexLive.cfg: PROPERTIES ReqProgress and DirProgress, PTst's specs; UniProgress to NakcProgress (no
// message stays in its slot) are how P delivers every message sent. The safety it rests on is proved here again.
Proof MCFlashWithMutexLive_cfg {
    prove setup, routing, requests, replaces, busy, round, owner, copies, sharers, Coherence, Lemma_1, Lemma_2_3,
        Lemma_4;
}
