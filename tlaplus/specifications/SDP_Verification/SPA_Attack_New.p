// SPA_Attack_New.tla as P: the SDP design fixed against the NAT attack. A User sends its SPA, naming the TCP link it
// will open (CliIP, CliPort, encrypted), and that link's SYN at once; the Controller drops a replay (an ID and Tstamp
// it took before) or a spoof (a wrong HMAC), else has the Firewall admit that exact 4-tuple; the Firewall passes
// segments a rule admits to the Server and drops the rest. The Attacker shares the user's IP behind NAT: it sniffs,
// replays or spoofs an SPA, then tries the server with what it learnt. A Wire machine is TLA's AuthChannel and
// FwDataChannel: it carries the endpoints' packets in the order sent, numbering SPAs, which the Controller takes in
// that order as from a queue, and copies the user's to the Attacker when it sniffs. Return segments go straight to the
// endpoint, as in TLA.
// P differs: logs and counters (SpoofSession, sniffCount...) are announced to PTst's specs, not kept; SelLocalPort's
// CHOOSE is the lowest port, as TLC picks; Encrypt is d + k (TLA's XOR, any cipher whose Decrypt undoes it).
// UsrReConnectServer's guard reads the Firewall's drop log and rules: the Firewall tells the user (eRetry) when a rule
// it adds admits a SYN it dropped. A sniff takes the first new SPA or SYN; AttackerProbeSvr's DataKnowledge' =
// AuthKnowledge \ {..} is read as DataKnowledge \ {..}; aTCPLinkSet's AuthID is left out (a forged SPA is tried once).

enum tFlag { SYN, SYN_ACK, ACK }
type tSpa = (src: int, sport: int, id: int, t: int, cliIP: int, cliPort: int, svrIP: int, svrPort: int, mac: int,
    attacker: bool); // attacker: TLA's Type, which only the Wire reads (PureChannel)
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
event eRetry;                          // a dropped SYN is now admitted
event eSniffSpa: (spa: tSpa);
event eSniffSeg: (seg: tSeg);
event eForge: (spa: tSpa);             // AuthKnowledge's item, to spoof or replay
event eBrutal: (spa: tSpa);            // aSession's item, to try the server with
event eProbe: (seg: tSeg);             // DataKnowledge's item
// told to PTst's specs
event eAccepted: (spa: tSpa);
event eRejected: (spa: tSpa, replay: bool);
event eRuleAdded: (rule: tTuple);
event eDropped: (seg: tSeg);
event eCaptured: (spa: tSpa);
event eForged: (spa: tSpa);
event eLink: (from: machine, link: tTuple, established: bool, retrans: bool); // an endpoint's TCP link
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

// ClientCfg, SvrCfg, AttackerCfg and the port bases. NAT_FLAG: the attacker behind the user's NAT shares its IP, and
// NAT keeps their ports apart (the ASSUME's comment): the attacker's from its base up, above the user's two, which is
// more than the ASSUME's USER_BASEPORT # ATTACKER_BASEPORT (with the bases 1 apart the attacker takes the user's link)
pure clientIP(): int;
pure loginID(): int;
pure key(): int;
pure svrIP(): int;
pure svrPort(): int;
pure attackerIP(): int;
pure userBase(): int;
pure attackerBase(): int;
init-condition attackerIP() == clientIP() ==> userBase() + 1 < attackerBase();

pure enc(d: int, k: int): int = d + k;
pure dec(d: int, k: int): int = d - k;
pure hmac(src: int, id: int, t: int, cliIP: int, cliPort: int, svrIP: int, svrPort: int, k: int): int =
    enc(src + id + t + cliIP + cliPort + svrIP + svrPort, k);
// the user's one SPA (uTstamp 0) and the link it names
pure userSpa(): tSpa = (src = clientIP(), sport = userBase(), id = loginID(), t = 0, cliIP = enc(clientIP(), key()),
    cliPort = enc(userBase() + 1, key()), svrIP = enc(svrIP(), key()), svrPort = enc(svrPort(), key()),
    mac = hmac(clientIP(), loginID(), 0, enc(clientIP(), key()), enc(userBase() + 1, key()), enc(svrIP(), key()),
        enc(svrPort(), key()), key()), attacker = false);
pure userLink(): tTuple = (src = clientIP(), sport = userBase() + 1, dst = svrIP(), dport = svrPort());
fun TupleOf(s: tSeg): tTuple {
    return (src = s.src, sport = s.sport, dst = s.dst, dport = s.dport);
}
fun SegOf(l: tTuple, flag: tFlag, from: machine): tSeg {
    return (src = l.src, sport = l.sport, dst = l.dst, dport = l.dport, flag = flag, from = from);
}

// UsrConnectServerEnhance, then UsrReConnectServer and UsrRcvSynAck
machine User {
    var retrans: bool; // the link's Retrans: its SYN sent again
    start state Start {
        entry {
            retrans = false;
            announce eLink, (from = this, link = userLink(), established = false, retrans = false);
            send wire(), eSpa, (spa = userSpa(),);
            send wire(), eSeg, (seg = SegOf(userLink(), SYN, this),);
            goto Connecting;
        }
    }
    state Connecting {
        on eRetry do {
            retrans = true;
            announce eLink, (from = this, link = userLink(), established = false, retrans = true);
            send wire(), eSeg, (seg = SegOf(userLink(), SYN, this),);
            goto Reconnecting;
        }
        on eSynAck do (m: (seg: tSeg)) {
            Established();
        }
    }
    state Reconnecting {
        on eSynAck do (m: (seg: tSeg)) {
            Established();
        }
    }
    state Connected {}

    fun Established() {
        announce eLink, (from = this, link = userLink(), established = true, retrans = retrans);
        send wire(), eSeg, (seg = SegOf(userLink(), ACK, this),);
        goto Connected;
    }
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

// SDPSvrProcSpaAuthEx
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
            } else if (!(s.id in accounts) ||
                    hmac(s.src, s.id, s.t, s.cliIP, s.cliPort, s.svrIP, s.svrPort, accounts[s.id]) != s.mac) {
                announce eRejected, (spa = s, replay = false); // SDPSvrAntiSpoof
            } else {
                k = accounts[s.id];
                seen += ((id = s.id, t = s.t));
                accepted += (s);
                announce eAccepted, (spa = s,);
                send firewall(), eAddRule, (rule = (src = dec(s.cliIP, k), sport = dec(s.cliPort, k),
                    dst = dec(s.svrIP, k), dport = dec(s.svrPort, k)),);
            }
        }
    }
}

// FwProcAclCfg and FwProcEndPointAccessEx: 4-tuple rules only
machine Firewall {
    var rules: set[tTuple];             // AclRuleSet
    var dropped: map[tTuple, machine];  // DropPackets, by 4-tuple: who sent it
    start state Start {
        entry {
            rules = default(set[tTuple]);
            dropped = default(map[tTuple, machine]);
            goto Working;
        }
    }
    state Working {
        on eAddRule do (m: (rule: tTuple)) {
            if (!(m.rule in rules)) {
                rules += (m.rule);
                announce eRuleAdded, (rule = m.rule,);
                if (m.rule in dropped) {
                    send dropped[m.rule], eRetry;
                }
            }
        }
        on eIngress do (m: (seg: tSeg)) {
            if (TupleOf(m.seg) in rules) {
                send server(), eForward, (seg = m.seg,);
            } else {
                dropped[TupleOf(m.seg)] = m.seg.from;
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
                announce eLink, (from = this, link = l, established = true, retrans = false);
                send wire(), eSeg, (seg = SegOf(l, ACK, this),);
            }
        }
    }
    fun Connect(ip: int, port: int) {
        var l: tTuple;
        l = (src = attackerIP(), sport = attackerBase() + counter, dst = ip, dport = port);
        counter = counter + 1;
        links[l.sport] = false;
        announce eLink, (from = this, link = l, established = false, retrans = false);
        send wire(), eSeg, (seg = SegOf(l, SYN, this),);
    }
}

// a replay or spoof of the user's SPA
pure forgery(s: tSpa): bool = s.attacker && (s.t == 0 || s.t == 1) && s.src == userSpa().src &&
    s.sport == userSpa().sport && s.id == userSpa().id && s.cliIP == userSpa().cliIP &&
    s.cliPort == userSpa().cliPort && s.svrIP == userSpa().svrIP && s.svrPort == userSpa().svrPort &&
    s.mac == userSpa().mac;
pure userSeg(s: tSeg): bool = s.from == user() && s.src == clientIP() && s.sport == userBase() + 1 &&
    s.dst == svrIP() && s.dport == svrPort() && (s.flag == SYN || s.flag == ACK);
pure userSyn(s: tSeg): bool = userSeg(s) && s.flag == SYN;
pure attackerSeg(s: tSeg): bool = s.from == attacker() && s.src == attackerIP() && s.sport >= attackerBase() &&
    (s.flag == SYN || s.flag == ACK);
pure numbered(): bool = !(wire() is Start) && userSpa() in wire().place; // the Wire has carried the user's SPA
pure taken(): bool = !(controller() is Start) && (id = loginID(), t = 0) in controller().seen;
pure ruled(): bool = !(firewall() is Start) && userLink() in firewall().rules;
pure dropped(): bool = !(firewall() is Start) && userLink() in firewall().dropped;
pure opened(): bool = !(server() is Start) && userLink() in server().tcbs;
pure connecting(): bool = user() is Connecting || user() is Reconnecting;

Lemma setup {
    invariant one_wire: wire() is Wire && forall (w: Wire) :: w == wire();
    invariant one_controller: controller() is Controller && forall (c: Controller) :: c == controller();
    invariant one_firewall: firewall() is Firewall && forall (f: Firewall) :: f == firewall();
    invariant one_server: server() is Server && forall (s: Server) :: s == server();
    invariant one_user: user() is User && forall (u: User) :: u == user();
    invariant one_attacker: attacker() is Attacker && forall (a: Attacker) :: a == attacker();
    invariant nat: attackerIP() == clientIP() ==> userBase() + 1 < attackerBase();
}
Lemma routing {
    invariant spa_to: forall (e: eSpa, m: machine) :: sent e && e targets m ==> m == wire();
    invariant spain_to: forall (e: eSpaIn, m: machine) :: sent e && e targets m ==> m == controller();
    invariant seg_to: forall (e: eSeg, m: machine) :: sent e && e targets m ==> m == wire();
    invariant ingress_to: forall (e: eIngress, m: machine) :: sent e && e targets m ==> m == firewall();
    invariant forward_to: forall (e: eForward, m: machine) :: sent e && e targets m ==> m == server();
    invariant rule_to: forall (e: eAddRule, m: machine) :: sent e && e targets m ==> m == firewall();
    invariant synack_to: forall (e: eSynAck, m: machine) :: sent e && e targets m ==> m == user();
    invariant retry_to: forall (e: eRetry, m: machine) :: sent e && e targets m ==> m == user();
    invariant sniffspa_to: forall (e: eSniffSpa, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant sniffseg_to: forall (e: eSniffSeg, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant forge_to: forall (e: eForge, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant brutal_to: forall (e: eBrutal, m: machine) :: sent e && e targets m ==> m == attacker();
    invariant probe_to: forall (e: eProbe, m: machine) :: sent e && e targets m ==> m == attacker();
}
// What each packet can be: the user's SPA or a forgery of it, the user's link or the attacker's own address
Lemma packets {
    invariant spa_is: forall (e: eSpa) :: sent e ==> e.spa == userSpa() || forgery(e.spa);
    invariant spain_is: forall (e: eSpaIn) :: sent e ==> e.spa == userSpa() || forgery(e.spa);
    invariant sniffspa_is: forall (e: eSniffSpa) :: sent e ==> e.spa == userSpa();
    invariant forge_is: forall (e: eForge) :: sent e ==> e.spa == userSpa();
    invariant brutal_is: forall (e: eBrutal) :: sent e ==> forgery(e.spa);
    invariant seg_is: forall (e: eSeg) :: sent e ==> userSeg(e.seg) || attackerSeg(e.seg);
    invariant ingress_is: forall (e: eIngress) :: sent e ==> userSeg(e.seg) || attackerSeg(e.seg);
    invariant sniffseg_is: forall (e: eSniffSeg) :: sent e ==> userSeg(e.seg);
    invariant probe_is: forall (e: eProbe) :: sent e ==> userSeg(e.seg);
    invariant counter: !(attacker() is Start) ==> attacker().counter >= 0;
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
// The Controller accepts the user's SPA alone, so the Firewall admits the user's link alone
Lemma admitted {
    invariant accepted_user: forall (s: tSpa) :: !(controller() is Start) && s in controller().accepted ==>
        s == userSpa();
    invariant rule_user: forall (e: eAddRule) :: sent e ==> e.rule == userLink();
    invariant rules_user: forall (r: tTuple) :: !(firewall() is Start) && r in firewall().rules ==> r == userLink();
    invariant forward_user: forall (e: eForward) :: sent e ==> userSeg(e.seg);
    invariant tcbs_user: forall (t: tTuple) :: !(server() is Start) && t in server().tcbs ==> t == userLink() &&
        server().tcbs[t].from == user();
    invariant synack_user: forall (e: eSynAck) :: sent e ==> e.seg.from == user();
    invariant dropped_user: dropped() ==> firewall().dropped[userLink()] == user();
}
// The user's link: one SYN on its way at a time, a SYN_ACK only to a user waiting for it, eRetry only after a drop
Lemma link {
    invariant start_quiet: user() is Start ==> !dropped() && !opened() && !ruled() && !taken() &&
        (forall (e: eSeg) :: !(inflight e && userSeg(e.seg))) && (forall (e: eIngress) :: !(inflight e &&
        userSeg(e.seg))) && (forall (e: eForward) :: !inflight e) && (forall (e: eRetry) :: !inflight e) &&
        (forall (e: eAddRule) :: !inflight e);
    invariant syn_seg: forall (a: eSeg, b: eSeg) :: inflight a && inflight b && userSyn(a.seg) && userSyn(b.seg) ==>
        a == b && connecting() && !opened() && (user() is Connecting ==> !dropped());
    invariant syn_ingress: forall (a: eIngress, b: eIngress) :: inflight a && inflight b && userSyn(a.seg) &&
        userSyn(b.seg) ==> a == b && connecting() && !opened() && (user() is Connecting ==> !dropped());
    invariant syn_forward: forall (a: eForward, b: eForward) :: inflight a && inflight b && userSyn(a.seg) &&
        userSyn(b.seg) ==> a == b && connecting() && !opened() && (user() is Connecting ==> !dropped());
    invariant syn_seg_ingress: forall (a: eSeg, b: eIngress) :: !(inflight a && inflight b && userSyn(a.seg) &&
        userSyn(b.seg));
    invariant syn_seg_forward: forall (a: eSeg, b: eForward) :: !(inflight a && inflight b && userSyn(a.seg) &&
        userSyn(b.seg));
    invariant syn_ingress_forward: forall (a: eIngress, b: eForward) :: !(inflight a && inflight b &&
        userSyn(a.seg) && userSyn(b.seg));
    invariant ack_connected: forall (e: eSeg, f: eIngress, g: eForward) ::
        (inflight e && userSeg(e.seg) && e.seg.flag == ACK ==> user() is Connected) &&
        (inflight f && userSeg(f.seg) && f.seg.flag == ACK ==> user() is Connected) &&
        (inflight g && g.seg.flag == ACK ==> user() is Connected);
    invariant forward_ruled: forall (e: eForward) :: inflight e ==> ruled();
    invariant opened_ruled: opened() ==> ruled();
    invariant synack_one: forall (e: eSynAck, f: eSynAck) :: inflight e ==> connecting() && opened() &&
        (inflight f ==> e == f);
    invariant synack_retry: forall (e: eSynAck, f: eRetry) :: !(inflight e && inflight f);
    invariant dropped_first: user() is Connecting && dropped() ==> !opened();
    invariant retry_one: forall (e: eRetry, f: eRetry) :: inflight e ==> user() is Connecting && ruled() &&
        dropped() && (inflight f ==> e == f);
    invariant reconnecting: user() is Reconnecting ==> ruled() && dropped();
    invariant connected: user() is Connected ==> ruled() && opened() &&
        (forall (e: eSynAck) :: !inflight e) && (forall (e: eRetry) :: !inflight e) &&
        (forall (e: eSeg) :: !(inflight e && userSyn(e.seg))) && (forall (e: eIngress) :: !(inflight e &&
        userSyn(e.seg))) && (forall (e: eForward) :: !(inflight e && userSyn(e.seg)));
}

// SPASafeLaw: the attacker never has an SPA accepted
Theorem SPASafeLaw {
    invariant spa_safe: forall (s: tSpa) :: !(controller() is Start) && s in controller().accepted ==> !s.attacker;
}
// DataAccessSafeLaw: the attacker never establishes a link to the server
Theorem DataAccessSafeLaw {
    invariant data_safe: forall (p: int) :: !(attacker() is Start) && p in attacker().links ==>
        !attacker().links[p];
}

// SDP_Attack_New_Solution_Spec/MC.cfg: INVARIANTS SPASafeLaw and DataAccessSafeLaw, for MC.tla's constants; here any
// IPs, ports and key with the attacker's ports apart from the user's where NAT gives them one IP. Its PROPERTYs, all
// <>[] of a state (SPA_AvailableProperty, SPA_AntiDosProperty, UserAccessAvailProperty, SvrHidenProperty,
// FwRuleConsistentProperty, FwCorrectProperty), are PTst's specs.
Proof SDP_Attack_New_Solution_Spec_MC_cfg {
    prove setup, routing, packets, order, admitted, link, SPASafeLaw, DataAccessSafeLaw;
}
