// SPA_Attack.tla as P: the SDP design (SPA, fwknop) and its flaw behind NAT. A User sends its SPA, then the SYN of a
// TCP link to the server; the Controller drops a replay (an ID and Tstamp it took before) or a spoof (a wrong HMAC),
// else has the Firewall admit the SPA's source IP to the server on any port, a rule that ages; a segment that rule
// admits passes to the Server and adds a rule for its exact 4-tuple, others are dropped. The Attacker shares the user's
// IP behind NAT: it sniffs the user's SYN and connects from its own port, which the user's rule admits:
// DataAccessSafeLaw fails, as upstream. A Wire machine is TLA's AuthChannel and FwDataChannel: it carries the
// endpoints' packets in the order sent, numbering SPAs, which the Controller takes in that order as from a queue, and
// copies the user's to the Attacker when it sniffs. Return segments go straight to the endpoint, as in TLA.
// P differs: logs and counters (SpoofSession, sniffCount...) are announced to PTst's specs, not kept; SelLocalPort's
// CHOOSE is the lowest port, as TLC picks; Encrypt is d + k (TLA's XOR, any cipher whose Decrypt undoes it). A sniff
// takes the first new SPA or SYN; AttackerProbeSvr's DataKnowledge' = AuthKnowledge \ {..} is read as DataKnowledge \
// {..}; aTCPLinkSet's AuthID is left out (a forged SPA is tried once); FwProcAclTimeOut is an eAge the Firewall
// sends itself as it adds a rule, so it comes after what was queued then (put off at will, it starves UserAccess).
// verify: machines=6

enum tFlag { SYN, SYN_ACK, ACK }
// attacker: TLA's Type, which only the Wire reads (PureChannel)
type tSpa = (src: int, sport: int, id: int, t: int, svrIP: int, svrPort: int, mac: int, attacker: bool);
type tSeg = (src: int, sport: int, dst: int, dport: int, flag: tFlag, from: machine); // from: Type, for the reply
type tTuple = (src: int, sport: int, dst: int, dport: int); // an ACL rule, a TCB's key
type tTcb = (from: machine, established: bool);

event eSpa: (spa: tSpa);               // to the Wire
event eSpaIn: (spa: tSpa, nr: int);    // AuthChannel, the nr-th SPA
event eSeg: (seg: tSeg);               // to the Wire
event eIngress: (seg: tSeg);           // FwDataChannel
event eForward: (seg: tSeg);           // sChannel
event eSynAck: (seg: tSeg);            // uChannel, aChannel
event eAddRule: (rule: tTuple);        // FwCtlChannel
event eAge: (rule: tTuple);            // FwProcAclTimeOut
event eConnect;                        // UsrConnectSvr
event eSniffSpa: (spa: tSpa);
event eSniffSeg: (seg: tSeg);
event eForge: (spa: tSpa);             // AuthKnowledge's item, to spoof or replay
event eBrutal: (spa: tSpa);            // aSession's item, to try the server with
event eProbe: (seg: tSeg);             // DataKnowledge's item
// told to PTst's specs
event eAccepted: (spa: tSpa);
event eRejected: (spa: tSpa, replay: bool);
event eRuleAdded: (rule: tTuple);
event eRuleAged: (rule: tTuple);
event eDropped: (seg: tSeg);
event eCaptured: (spa: tSpa);
event eForged: (spa: tSpa);
event eLink: (from: machine, link: tTuple, established: bool); // an endpoint's TCP link
event eTcb: (link: tTuple, tcb: tTcb);

pure wire(): Wire;
pure controller(): Controller;
pure firewall(): Firewall;
pure server(): Server;
pure user(): User;
pure attacker(): Attacker;
init-condition wire() is Wire && forall (w: Wire) :: w == wire();
init-condition controller() is Controller && forall (c: Controller) :: c == controller();
init-condition firewall() is Firewall && forall (f: Firewall) :: f == firewall();
init-condition server() is Server && forall (s: Server) :: s == server();
init-condition user() is User && forall (u: User) :: u == user();
init-condition attacker() is Attacker && forall (a: Attacker) :: a == attacker();

// ClientCfg, SvrCfg, AttackerCfg, the port bases and MATCH_ANY, with the ASSUMEs; NAT_FLAG, as MC.tla's: the attacker
// shares the user's IP
pure clientIP(): int;
pure loginID(): int;
pure key(): int;
pure svrIP(): int;
pure svrPort(): int;
pure attackerIP(): int;
pure userBase(): int;
pure attackerBase(): int;
pure matchAny(): int;
init-condition attackerIP() == clientIP() && userBase() != attackerBase();
init-condition svrIP() != clientIP() && svrIP() != attackerIP();

pure enc(d: int, k: int): int = d + k;
pure dec(d: int, k: int): int = d - k;
pure hmac(src: int, id: int, t: int, svrIP: int, svrPort: int, k: int): int = enc(src + id + t + svrIP + svrPort, k);
// the user's one SPA (uTstamp 0), and its link: LatestAuthSession's port + 1
pure userSpa(): tSpa = (src = clientIP(), sport = userBase(), id = loginID(), t = 0, svrIP = enc(svrIP(), key()),
    svrPort = enc(svrPort(), key()), mac = hmac(clientIP(), loginID(), 0, enc(svrIP(), key()), enc(svrPort(), key()),
    key()), attacker = false);
pure userLink(): tTuple = (src = clientIP(), sport = userBase() + 1, dst = svrIP(), dport = svrPort());
fun TupleOf(s: tSeg): tTuple {
    return (src = s.src, sport = s.sport, dst = s.dst, dport = s.dport);
}
fun SegOf(l: tTuple, flag: tFlag, from: machine): tSeg {
    return (src = l.src, sport = l.sport, dst = l.dst, dport = l.dport, flag = flag, from = from);
}

// UsrCommitSpaAuth, UsrConnectSvr and UsrRcvSynAck
machine User {
    start state Start {
        entry {
            send wire(), eSpa, (spa = userSpa(),);
            send this, eConnect;
            goto AuthEnd;
        }
    }
    state AuthEnd {
        on eConnect do {
            announce eLink, (from = this, link = userLink(), established = false);
            send wire(), eSeg, (seg = SegOf(userLink(), SYN, this),);
            goto Connecting;
        }
    }
    state Connecting {
        on eSynAck do (m: (seg: tSeg)) {
            announce eLink, (from = this, link = userLink(), established = true);
            send wire(), eSeg, (seg = SegOf(userLink(), ACK, this),);
            goto Connected;
        }
    }
    state Connected {}
}

// The network between the endpoints and the SDP gateways
machine Wire {
    var nr: int;                // SPAs carried so far
    var place: map[tSpa, int];  // each SPA carried, by its place in AuthChannel
    start state Start {
        entry {
            nr = 0;
            place = default(map[tSpa, int]);
            goto Carrying;
        }
    }
    state Carrying {
        on eSpa do (m: (spa: tSpa)) {
            send controller(), eSpaIn, (spa = m.spa, nr = nr);
            place[m.spa] = nr;
            nr = nr + 1;
            if (!m.spa.attacker && $) { // AttackerSniffAuthChannel, of the user's (PureChannel)
                send attacker(), eSniffSpa, (spa = m.spa,);
            }
        }
        on eSeg do (m: (seg: tSeg)) {
            send firewall(), eIngress, (seg = m.seg,);
            if (m.seg.from == user() && $) { // AttackerSniffDataChannel
                send attacker(), eSniffSeg, (seg = m.seg,);
            }
        }
    }
}

// SDPSvrProcSpaAuth
machine Controller {
    var next: int;                        // the next SPA to take, by its place
    var accounts: map[int, int];          // Account: ClientID to Key
    var seen: set[(id: int, t: int)];     // the anti-replay window: SDPSucSession's IDs and Tstamps
    var accepted: set[tSpa];              // SDPSucSession
    start state Start {
        entry {
            next = 0;
            accounts = default(map[int, int]);
            accounts[loginID()] = key();
            seen = default(set[(id: int, t: int)]);
            accepted = default(set[tSpa]);
            goto Working;
        }
    }
    state Working {
        on eSpaIn do (m: (spa: tSpa, nr: int)) {
            var s: tSpa;
            var k: int;
            s = m.spa;
            if (m.nr != next) { // not at AuthChannel's head yet
                send this, eSpaIn, (spa = s, nr = m.nr);
                return;
            }
            next = next + 1;
            if ((id = s.id, t = s.t) in seen) { // SDPSvrAntiReplayAtk
                announce eRejected, (spa = s, replay = true);
            } else if (!(s.id in accounts) || hmac(s.src, s.id, s.t, s.svrIP, s.svrPort, accounts[s.id]) != s.mac) {
                announce eRejected, (spa = s, replay = false); // SDPSvrAntiSpoof
            } else {
                k = accounts[s.id];
                seen += ((id = s.id, t = s.t));
                accepted += (s);
                announce eAccepted, (spa = s,);
                send firewall(), eAddRule, (rule = (src = s.src, sport = matchAny(), dst = dec(s.svrIP, k),
                    dport = dec(s.svrPort, k)),);
            }
        }
    }
}

// FwProcAclCfg, FwProcEndPointAccess and FwProcAclTimeOut
machine Firewall {
    var rules: set[tTuple]; // AclRuleSet
    start state Start {
        entry {
            rules = default(set[tTuple]);
            goto Working;
        }
    }
    state Working {
        on eAddRule do (m: (rule: tTuple)) {
            if (!(m.rule in rules)) {
                rules += (m.rule);
                announce eRuleAdded, (rule = m.rule,);
                send this, eAge, (rule = m.rule,);
            }
        }
        on eAge do (m: (rule: tTuple)) {
            if (m.rule in rules) {
                rules -= (m.rule);
                announce eRuleAged, (rule = m.rule,);
            }
        }
        on eIngress do (m: (seg: tSeg)) {
            var l: tTuple;
            l = TupleOf(m.seg);
            if (l.sport != matchAny() && l in rules) { // AclMatch4Tuple
                send server(), eForward, (seg = m.seg,);
            } else if ((src = l.src, sport = matchAny(), dst = l.dst, dport = l.dport) in rules) { // AclMatch3Tuple
                rules += (l); // CreateRelatedRule
                announce eRuleAdded, (rule = l,);
                send server(), eForward, (seg = m.seg,);
            } else {
                announce eDropped, (seg = m.seg,);
            }
        }
    }
}

// ServerRcvTCPSyn and ServerRcvTcpAck; a duplicate SYN is ignored
machine Server {
    var tcbs: map[tTuple, tTcb]; // sTCPLinkSet, by the client's 4-tuple
    start state Start {
        entry {
            tcbs = default(map[tTuple, tTcb]);
            goto Listen;
        }
    }
    state Listen {
        on eForward do (m: (seg: tSeg)) {
            var l: tTuple;
            l = TupleOf(m.seg);
            if (m.seg.flag == SYN && !(l in tcbs)) {
                tcbs[l] = (from = m.seg.from, established = false);
                announce eTcb, (link = l, tcb = tcbs[l]);
                send m.seg.from, eSynAck, (seg = (src = l.dst, sport = l.dport, dst = l.src, dport = l.sport,
                    flag = SYN_ACK, from = m.seg.from),);
            } else if (m.seg.flag == ACK && l in tcbs && !tcbs[l].established) {
                tcbs[l] = (from = tcbs[l].from, established = true);
                announce eTcb, (link = l, tcb = tcbs[l]);
            }
        }
    }
}

// Sniffs (AttackerSniffAuthChannel, AttackerSniffDataChannel), forges (AttackerSpoofAuth or AttackerReplayAuth), and
// tries the server (AttackerBrutalAttck with a forged SPA's encrypted SvrIP, AttackerProbeSvr with a sniffed SYN's)
machine Attacker {
    var capAuth: set[int];        // CapAuthMsg's Tstamps
    var capData: bool;            // CapDataMsg holds the server's address
    var counter: int;             // aCounter
    var links: map[int, bool];    // aTCPLinkSet: by local port, established
    start state Start {
        entry {
            capAuth = default(set[int]);
            capData = false;
            counter = 0;
            links = default(map[int, bool]);
            goto Listen;
        }
    }
    state Listen {
        on eSniffSpa do (m: (spa: tSpa)) {
            if (!(m.spa.t in capAuth)) {
                capAuth += (m.spa.t);
                announce eCaptured, (spa = m.spa,);
                send this, eForge, (spa = m.spa,);
            }
        }
        on eForge do (m: (spa: tSpa)) {
            var f: tSpa;
            f = m.spa;
            f.attacker = true;
            if ($) { // SpoofAuthMsg: the SN increased, the rest kept
                f.t = f.t + 1;
            }
            announce eForged, (spa = f,);
            send wire(), eSpa, (spa = f,);
            send this, eBrutal, (spa = f,);
        }
        on eBrutal do (m: (spa: tSpa)) {
            Connect(m.spa.svrIP, m.spa.svrPort);
        }
        on eSniffSeg do (m: (seg: tSeg)) {
            if (!capData && m.seg.flag == SYN) {
                capData = true;
                send this, eProbe, (seg = m.seg,);
            }
        }
        on eProbe do (m: (seg: tSeg)) {
            Connect(m.seg.dst, m.seg.dport);
        }
        on eSynAck do (m: (seg: tSeg)) { // AttackerRcvSynAck
            var l: tTuple;
            l = (src = m.seg.dst, sport = m.seg.dport, dst = m.seg.src, dport = m.seg.sport);
            if (l.sport in links && !links[l.sport]) {
                links[l.sport] = true;
                announce eLink, (from = this, link = l, established = true);
                send wire(), eSeg, (seg = SegOf(l, ACK, this),);
            }
        }
    }
    fun Connect(ip: int, port: int) {
        var l: tTuple;
        l = (src = attackerIP(), sport = attackerBase() + counter, dst = ip, dport = port);
        counter = counter + 1;
        links[l.sport] = false;
        announce eLink, (from = this, link = l, established = false);
        send wire(), eSeg, (seg = SegOf(l, SYN, this),);
    }
}

// a replay or spoof of the user's SPA
pure forgery(s: tSpa): bool = s.attacker && (s.t == 0 || s.t == 1) && s.src == userSpa().src &&
    s.sport == userSpa().sport && s.id == userSpa().id && s.svrIP == userSpa().svrIP &&
    s.svrPort == userSpa().svrPort && s.mac == userSpa().mac;
pure numbered(): bool = !(wire() is Start) && userSpa() in wire().place; // the Wire has carried the user's SPA
pure taken(): bool = !(controller() is Start) && (id = loginID(), t = 0) in controller().seen;

Lemma setup {
    invariant one_wire: wire() is Wire && forall (w: Wire) :: w == wire();
    invariant one_controller: controller() is Controller && forall (c: Controller) :: c == controller();
    invariant one_firewall: firewall() is Firewall && forall (f: Firewall) :: f == firewall();
    invariant one_server: server() is Server && forall (s: Server) :: s == server();
    invariant one_user: user() is User && forall (u: User) :: u == user();
    invariant one_attacker: attacker() is Attacker && forall (a: Attacker) :: a == attacker();
}
// Who sends what to whom: a segment comes from an endpoint
Lemma routing {
    invariant spa_to: forall (e: eSpa, m: machine) :: sent e && e targets m ==> m == wire();
    invariant spain_to: forall (e: eSpaIn, m: machine) :: sent e && e targets m ==> m == controller();
    invariant sniffspa_to: forall (e: eSniffSpa, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant forge_to: forall (e: eForge, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant seg_from: forall (e: eSeg) :: sent e ==> e.seg.from == user() || e.seg.from == attacker();
    invariant ingress_from: forall (e: eIngress) :: sent e ==> e.seg.from == user() || e.seg.from == attacker();
    invariant forward_from: forall (e: eForward) :: sent e ==> e.seg.from == user() || e.seg.from == attacker();
}
// What an SPA can be: the user's, or a forgery of it
Lemma spas {
    invariant spa_is: forall (e: eSpa) :: sent e ==> e.spa == userSpa() || forgery(e.spa);
    invariant spain_is: forall (e: eSpaIn) :: sent e ==> e.spa == userSpa() || forgery(e.spa);
    invariant sniffspa_is: forall (e: eSniffSpa) :: sent e ==> e.spa == userSpa();
    invariant forge_is: forall (e: eForge) :: sent e ==> e.spa == userSpa();
    invariant accounts: !(controller() is Start) ==> loginID() in controller().accounts &&
        controller().accounts[loginID()] == key();
}
// AuthChannel's order: the Wire numbers SPAs as they come, the Controller takes them by number, and the attacker
// learns the user's SPA only from the Wire, so a forgery comes after it
Lemma order {
    invariant spain_nr: forall (e: eSpaIn) :: inflight e ==> !(wire() is Start) && 0 <= e.nr && e.nr < wire().nr &&
        (!(controller() is Start) ==> controller().next <= e.nr);
    invariant spain_distinct: forall (e: eSpaIn, f: eSpaIn) :: inflight e && inflight f && e.nr == f.nr ==> e == f;
    invariant wire_first: wire() is Start && !(controller() is Start) ==> controller().next == 0;
    invariant wire_nr: !(wire() is Start) ==> 0 <= wire().nr && (!(controller() is Start) ==>
        controller().next <= wire().nr) && (numbered() ==> 0 <= wire().place[userSpa()] &&
        wire().place[userSpa()] < wire().nr);
    invariant user_nr: forall (e: eSpaIn) :: inflight e && e.spa == userSpa() ==> numbered() &&
        wire().place[userSpa()] == e.nr;
    invariant other_nr: forall (e: eSpaIn) :: inflight e && e.spa != userSpa() && numbered() ==>
        e.nr != wire().place[userSpa()];
    invariant forged_nr: forall (e: eSpaIn) :: inflight e && e.spa.attacker ==> numbered() &&
        wire().place[userSpa()] < e.nr;
    invariant user_once: forall (e: eSpa, f: eSpa) :: inflight e && e.spa == userSpa() ==> !numbered() &&
        (inflight f && f.spa == userSpa() ==> e == f);
    invariant user_start: user() is Start ==> !numbered() && forall (e: eSpa) :: !(inflight e && e.spa == userSpa());
    invariant known_sniff: forall (e: eSniffSpa) :: inflight e ==> numbered();
    invariant known_forge: forall (e: eForge) :: inflight e ==> numbered();
    invariant known_forged: forall (e: eSpa) :: inflight e && e.spa.attacker ==> numbered();
    invariant waiting: numbered() && !taken() && !(controller() is Start) ==>
        controller().next <= wire().place[userSpa()];
}
// SPASafeLaw: the attacker never has an SPA accepted
Theorem SPASafeLaw {
    invariant accepted_user: forall (s: tSpa) :: !(controller() is Start) && s in controller().accepted ==>
        s == userSpa();
    invariant spa_safe: forall (s: tSpa) :: !(controller() is Start) && s in controller().accepted ==> !s.attacker;
}
// DataAccessSafeLaw: the attacker never establishes a link to the server; it does, through the user's rule
Theorem DataAccessSafeLaw {
    invariant data_safe: forall (p: int) :: !(attacker() is Start) && p in attacker().links ==>
        !attacker().links[p];
}

// SDP_Attack_Spec/MC.cfg: INVARIANTS SPASafeLaw, which holds, and DataAccessSafeLaw, which fails as upstream: the
// attacker sniffs the user's SYN and connects from the user's IP, which the user's 3-tuple rule admits. Its PROPERTYs
// are PTst's specs but SvrHidenProperty, which the same attack breaks.
Proof SDP_Attack_Spec_MC_cfg {
    prove setup, routing, spas, order, SPASafeLaw;
    prove DataAccessSafeLaw using setup, routing;
}
