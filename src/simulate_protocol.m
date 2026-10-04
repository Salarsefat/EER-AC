function R = simulate_protocol(topo, proto, P, simSeed)
%SIMULATE_PROTOCOL  Round-based simulation of one routing protocol.
%
%   R = SIMULATE_PROTOCOL(topo, proto, P, simSeed)
%
%   topo    : deployment from MAKE_TOPOLOGY (fields N, x, y, E0)
%   proto   : 'EER-RL'  - Q-value routing of Mutombo et al. (2021)
%             'EER-DRL' - dynamic-weight Q-learning of Zhou and Wen (2026)
%             'EER-AC'  - proposed distributed actor-critic routing
%             'EER-H'   - nonlearned energy-aware forwarding with the same
%                         CH coverage and hand-over settings as EER-AC
%   P       : parameters from DEFAULT_PARAMS (variants via P.drl / P.ac)
%   simSeed : seed of the protocol's own randomness (exploration, sampling)
%
%   All protocols share the same architecture so that only the decision
%   rules differ:
%     1. (Re)election of cluster heads (CHs) when a protocol-specific
%        trigger fires; every alive non-sink-adjacent node pays one control
%        exchange (broadcast + reception of a P.Lctrl-bit packet).
%     2. Every alive node senses one reading (k bits) per round.
%     3. Nodes within Rc of the base station (BS) send directly to the BS.
%     4. Other non-CH nodes join the nearest alive CH within Rc and send to
%        it; nodes with no CH in range are orphans and route their own
%        reading.
%     5. A CH aggregates its members' readings into one k-bit packet and
%        routes it hop by hop. Candidate next hops are alive neighbours
%        within Rc that are closer to the BS (loop-free); the BS is used
%        directly whenever it is in range. The protocol picks the next hop.
%   Radio: first-order model, E_tx = Eelec*k + Eamp*k*d^2, E_rx = Eelec*k,
%   aggregation EDA*k per reading. Every reception is charged.
%
%   Output R holds per-round traces (R.tr), residual-energy snapshots,
%   relay-load counters and cluster snapshots. See SUMMARIZE_RUN.

tStart = tic;
rng(simSeed);
switch upper(proto)
    case 'EER-RL',  pid = 1;
    case 'EER-DRL', pid = 2;
    case 'EER-AC',  pid = 3;
    case 'EER-H',   pid = 3;
    otherwise, error('simulate_protocol:proto', 'Unknown protocol %s', proto);
end
heuristic = strcmpi(proto, 'EER-H');
if heuristic
    P.ac.policy = 'heuristic';
    P.ac.chScore = 'sc';
    P.ac.learnActor = false;
end

% Geometry and static quantities

N  = topo.N;
x  = topo.x(:);  y = topo.y(:);  E0 = topo.E0(:);
Rc = P.Rc;       k = P.k;
dB = sqrt((x - P.bs(1)).^2 + (y - P.bs(2)).^2);            % distance to BS
D  = sqrt((x - x.').^2 + (y - y.').^2);                      % pairwise
adj = D <= Rc;  adj(1:N+1:end) = false;
sinkAdj = dB <= Rc;                                          % BS in range
eTxB  = P.Eelec*k + P.Eamp*k*dB.^2;                          % node -> BS
eRx   = P.Eelec*k;
eDA   = P.EDA*k;
eCtrl = (P.Eelec*P.Lctrl + P.Eamp*P.Lctrl*Rc^2) + P.Eelec*P.Lctrl;

nb    = cell(N,1);          % candidate next hops (closer to BS, in range)
eTxNb = cell(N,1);          % matching transmission energy [J]
for u = 1:N
    v = find(adj(u,:) & (dB.' < dB(u)));
    nb{u}    = v;
    eTxNb{u} = P.Eelec*k + P.Eamp*k*(D(u,v).^2);
end
hopEst = max(1, ceil(dB/Rc));                                % hop estimate

% Protocol state

Q = []; Qd = {}; QdB = []; V = []; th = {};
switch pid
    case 1  % EER-RL: one Q-value per node
        pr = P.rl.p;  Emin0 = min(E0);  Emax0 = max(E0);
        if Emax0 > Emin0
            Q = pr*(E0 - Emin0)/(Emax0 - Emin0) + (1 - pr)./hopEst;
        else
            Q = 1./hopEst;
        end
    case 2  % EER-DRL: Q(s = node, a = next hop)
        Qd = cell(N,1);
        for u = 1:N, Qd{u} = zeros(1, numel(nb{u})); end
        QdB   = zeros(N,1);                  % Q of the action "send to BS"
        hmax  = max(hopEst);
        dmax  = max(dB);
        Ebar0 = mean(E0);
        if strcmpi(P.drl.energyNorm, 'mean'), Enorm = Ebar0*ones(N,1); else, Enorm = E0; end
    case 3  % EER-AC: critic V(node), actor theta(node, next hop)
        ac    = P.ac;
        ebar0 = mean(E0);
        eref  = P.Eelec*k + P.Eamp*k*Rc^2;   % one full-range transmission
        erxN  = eRx/eref;
        edaN  = eDA/eref;
        eTxBN = eTxB/eref;
        eTxNbN = cell(N,1);
        for u = 1:N, eTxNbN{u} = eTxNb{u}/eref; end
        kap = ac.kappa;  gam = ac.gamma;  gmx = ac.gmax;  eMin = ac.epsMin;
        if isnan(ac.kappaCH), kapCH = kap; else, kapCH = ac.kappaCH; end   % CH-cost exponent
        aC = ac.alphaC;  aA = ac.alphaA;  zeta = ac.zeta;  thMax = ac.thMax;
        cFail = ac.cFail;
        greedy = strcmpi(ac.policy, 'greedy');
        boltz  = strcmpi(ac.policy, 'boltz');
        betaQ  = ac.betaQ;
        learnActor = ac.learnActor && ~greedy;
        useCriticCH = strcmpi(ac.chScore, 'critic');
        if ~useCriticCH, dmax = max(dB); Ebar0 = mean(E0); end
        % Set-up phase: one outward sweep from the BS (distance-vector) gives
        % the initial critic; the initial actor is a soft-greedy policy.
        gE = min(max(E0/ebar0, eMin).^(-kap), gmx);
        V  = zeros(N,1);
        th = cell(N,1);
        [~, order] = sort(dB, 'ascend');
        for t0 = 1:N
            u = order(t0);
            v = nb{u};
            if sinkAdj(u)
                V(u)  = -eTxBN(u)*gE(u);
                th{u} = zeros(1, numel(v));
            elseif isempty(v)
                V(u)  = -cFail;
                th{u} = zeros(1, 0);
            else
                gv = gE(v);  gv = gv(:).';
                Vv = V(v);   Vv = Vv(:).';
                q  = -(eTxNbN{u}*gE(u) + erxN*gv) + gam*Vv;
                V(u)  = max(q);
                if boltz
                    th{u} = zeros(1, numel(v));   % look-ahead already informs pi
                else
                    th{u} = ac.beta0*(q - max(q));
                end
            end
        end
        mhat = 1/0.1 - 1;                    % expected members per CH (updated)
end

% A separate draw of traffic keeps each deployment's offered load paired
% across protocols, despite their different exploration random streams.
if P.trafficProb < 1
    rng(simSeed + 1000000);
    traffic = rand(N, P.maxRounds) < P.trafficProb;
    rng(simSeed);
else
    traffic = [];
end

% Traces

T  = P.maxRounds;
tr.alive = zeros(T,1);  tr.Econs = zeros(T,1);  tr.gen   = zeros(T,1);
tr.deliv = zeros(T,1);  tr.pktBS = zeros(T,1);  tr.nCH   = zeros(T,1);
tr.nOrph = zeros(T,1);  tr.elect = false(T,1);  tr.td    = nan(T,1);
tr.void  = zeros(T,1);  tr.aliveSA = zeros(T,1);  tr.tdRel = nan(T,1);
tr.hopSum = zeros(T,1);  tr.hopCnt = zeros(T,1);   % hops of delivered routed packets
tr.statusDecisions = zeros(T,1); tr.statusCandidates = zeros(T,1);
tr.statusEnergyActor = zeros(T,1); tr.statusEnergyGreedy = zeros(T,1);
tr.chargedControlJ = zeros(T,1); tr.chargedStatusBits = zeros(T,1);
tr.chargedStatusMessages = zeros(T,1); tr.startupBits = zeros(T,1);
snapR  = P.snapRounds(:).';
snapE  = zeros(N, numel(snapR));
relayCnt  = zeros(N,1);
relay1000 = [];
clusterSnap = struct('round', {}, 'isCH', {}, 'head', {});

E       = E0;
alive   = E > 0;
cachedE = E0;
isCH    = false(N,1);
Eelect  = E;
nElect  = 0;
lastRound = T;

% Rounds

for t = 1:T
    if ~any(alive)
        lastRound = t - 1;
        break;
    end
    cons = 0;  controlCons = 0; deliv = 0;  pkt = 0;  tdSum = 0;  tdN = 0;  voidDrop = 0;  relSum = 0;
    hopSum = 0;  hopCnt = 0;
    txd  = false(N,1);

    if t == 1 && pid == 3 && ~heuristic && P.status.charge && P.status.startup
        % One initial value advertisement per node. Each receiver pays for
        % every neighboring broadcast; radio range, not link distance,
        % determines broadcast transmit energy.
        b = P.status.actorBits;
        startupCost = b*(P.Eelec + P.Eamp*Rc^2) + b*P.Eelec*sum(adj,2);
        starting = find(alive);
        [E, alive, cc, okStart] = spend(E, alive, starting, startupCost(starting));
        cons = cons + cc; controlCons = controlCons + cc;
        tr.startupBits(t) = b*sum(okStart);
    end
    if pid == 3 && heuristic && P.status.charge && ...
            strcmpi(P.status.heurMode, 'periodic') && ...
            mod(t-1, P.status.beaconPeriod) == 0
        % One broadcast of residual energy per living node. All living
        % neighbors pay reception energy; later decisions use this cache.
        b = P.status.heurBits;
        senders = find(alive);
        liveAdj = adj & (alive * alive.');
        beaconCost = b*(P.Eelec + P.Eamp*Rc^2) + b*P.Eelec*sum(liveAdj,2);
        [E, alive, cc, okBeacon] = spend(E, alive, senders, beaconCost(senders));
        cons = cons + cc; controlCons = controlCons + cc;
        tr.chargedStatusBits(t) = b*sum(okBeacon);
        tr.chargedStatusMessages(t) = sum(okBeacon);
        cachedE(senders(okBeacon)) = E(senders(okBeacon));
    end

    % per-round global quantities
    if pid == 1
        Mprev = max(Q(alive));
    elseif pid == 2
        Ea  = E(alive);  Emn = min(Ea);  Emx = max(Ea);
        if Emx > Emn
            pT = 0.5 + 0.3*(mean(Ea) - Emn)/(Emx - Emn);          % Eq. (4)
        else
            pT = 0.8;
        end
        epsT = max(P.drl.epsEnd, P.drl.eps0*(P.drl.epsEnd/P.drl.eps0)^((t-1)/P.drl.epsRounds));
        alD  = P.drl.alpha;  gmD = P.drl.gamma;  vpen = P.drl.voidPen;
    end

    % cluster-head (re)election
    chIdx = find(isCH);
    switch pid
        case 1
            trig = any(E(chIdx) <= P.rl.rotFrac*Eelect(chIdx));
        case 2
            trig = (P.drl.rotFrac <= 0) || any(E(chIdx) < (1 - P.drl.rotFrac)*Eelect(chIdx));
        case 3
            trig = (ac.rotFrac <= 0) || any(E(chIdx) < (1 - ac.rotFrac)*Eelect(chIdx));
    end
    trig = trig || t == 1 || any(~alive(chIdx)) || (isempty(chIdx) && any(alive & ~sinkAdj));
    if trig
        elig   = alive & ~sinkAdj;
        nAlive = sum(alive);
        switch pid
            case 1
                score = Q;  elig = elig & (Q >= 0);
                cap = ceil(P.rl.chRatio*nAlive);
            case 2
                w1 = 0.5 + 0.3*(1 - mean(E(alive))/Ebar0);         % assumed w1(t)
                score = w1*(E./Enorm) + (1 - w1)*(1 - dB/dmax);    % Eq. (1)
                cap = ceil(P.drl.chRatio*nAlive);
            case 3
                if useCriticCH
                    gE = max(E/ebar0, eMin).^(-kapCH);             % uncapped for ranking
                    J  = (mhat*(erxN + edaN) + edaN).*gE - V;      % cost of serving as CH
                    score = -J;
                else
                    w1 = 0.5 + 0.3*(1 - mean(E(alive))/Ebar0);
                    score = w1*(E./E0) + (1 - w1)*(1 - dB/dmax);
                end
                cap = ceil(ac.chRatio*nAlive);
        end
        isCH   = elect_mis(score, elig, adj, cap);
        Eelect = E;
        nElect = nElect + 1;
        tr.elect(t) = true;
        cn = find(alive & ~sinkAdj);                               % control cost
        [E, alive, cc] = spend(E, alive, cn, eCtrl);
        cons = cons + cc;
        if pid == 3
            nch  = max(1, sum(isCH));
            mhat = max(1, (sum(elig) - nch)/nch);
        end
    end

    if isempty(traffic)
        active = alive;
    else
        active = alive & traffic(:,t);
    end
    gen = sum(active);                                             % readings sensed

    % sink-adjacent nodes: direct delivery
    sa = find(active & sinkAdj);
    if pid == 3
        gsa = min(max(E(sa)/ebar0, eMin).^(-kap), gmx);
    end
    [E, alive, cc, ok] = spend(E, alive, sa, eTxB(sa));
    cons  = cons + cc;
    deliv = deliv + sum(ok);
    pkt   = pkt + sum(ok);
    txd(sa(ok)) = true;
    if pid == 2 && any(ok)
        s2 = sa(ok);
        tdSum = tdSum + sum(abs(pT - QdB(s2)));  tdN = tdN + numel(s2);
        QdB(s2) = QdB(s2) + alD*(pT - QdB(s2));
    elseif pid == 3 && any(ok)
        s2 = sa(ok);
        dl = -eTxBN(s2).*gsa(ok) - V(s2);
        relSum = relSum + sum(abs(dl)./max(abs(V(s2)), 1e-3));
        V(s2) = V(s2) + aC*dl;
        tdSum = tdSum + sum(abs(dl));  tdN = tdN + numel(s2);
    end

    % members -> nearest CH in range
    chIdx = find(isCH & alive);
    mem   = find(active & ~isCH & ~sinkAdj);
    jm = zeros(0,1);  jc = zeros(0,1);  jd = zeros(0,1);  orph = mem;
    if ~isempty(chIdx) && ~isempty(mem)
        Dm = D(mem, chIdx);
        Dm(Dm > Rc) = Inf;
        [dmin, im] = min(Dm, [], 2);
        j    = isfinite(dmin);
        jm   = mem(j);  jc = im(j);  jd = dmin(j);
        orph = mem(~j);
    end
    [E, alive, cc, okm] = spend(E, alive, jm, P.Eelec*k + P.Eamp*k*jd.^2);
    cons = cons + cc;
    txd(jm(okm)) = true;
    cnt = zeros(numel(chIdx),1);
    if any(okm)
        cnt = accumarray(jc(okm), 1, [numel(chIdx) 1]);
    end
    own = double(active(chIdx));
    [E, alive, cc, okc] = spend(E, alive, chIdx, cnt*eRx + (cnt + own)*eDA);
    cons = cons + cc;

    orphA = orph(alive(orph));
    hasPayload = okc & (cnt + own > 0);
    src   = [chIdx(hasPayload); orphA];
    pay   = [cnt(hasPayload) + own(hasPayload); ones(numel(orphA),1)];

    % multi-hop routing of CH / orphan packets
    perm = randperm(numel(src));
    for s = perm
        u = src(s);  pl = pay(s);  hops = 0;
        while true
            if ~alive(u), break; end
            % BS in range: deliver directly
            if sinkAdj(u)
                c = eTxB(u);
                if E(u) >= c
                    if pid == 3
                        gu = min(max(E(u)/ebar0, eMin)^(-kap), gmx);
                        dl = -eTxBN(u)*gu - V(u);
                        relSum = relSum + abs(dl)/max(abs(V(u)), 1e-3);
                        V(u) = V(u) + aC*dl;  tdSum = tdSum + abs(dl);  tdN = tdN + 1;
                    elseif pid == 2
                        tdSum = tdSum + abs(pT - QdB(u));  tdN = tdN + 1;
                        QdB(u) = QdB(u) + alD*(pT - QdB(u));
                    end
                    E(u) = E(u) - c;  cons = cons + c;
                    deliv = deliv + pl;  pkt = pkt + 1;  txd(u) = true;
                    hopSum = hopSum + hops + 1;  hopCnt = hopCnt + 1;
                else
                    cons = cons + E(u);  E(u) = 0;  alive(u) = false;
                end
                break;
            end
            nbu  = nb{u};
            cidx = find(alive(nbu));
            if isempty(cidx)                                    % routing void
                voidDrop = voidDrop + pl;
                if pid == 3
                    dl = -cFail - V(u);
                    relSum = relSum + abs(dl)/max(abs(V(u)), 1e-3);
                    V(u) = V(u) + aC*dl;
                    tdSum = tdSum + abs(dl);  tdN = tdN + 1;
                end
                break;
            end
            if pid == 3 && heuristic && P.status.charge && ...
                    strcmpi(P.status.heurMode, 'fresh')
                % EER-H requests current 32-bit energy from each candidate
                % before applying its energy-per-progress decision rule.
                % Failed messages can kill a candidate or the requester.
                for h = 1:numel(cidx)
                    vq = nbu(cidx(h));
                    b = P.status.heurBits;
                    txCost = b*(P.Eelec + P.Eamp*D(u,vq)^2);
                    [E, alive, cc, okTx] = spend(E, alive, vq, txCost);
                    cons = cons + cc; controlCons = controlCons + cc;
                    if okTx
                        tr.chargedStatusBits(t) = tr.chargedStatusBits(t) + b;
                        tr.chargedStatusMessages(t) = tr.chargedStatusMessages(t) + 1;
                        [E, alive, cc] = spend(E, alive, u, b*P.Eelec);
                        cons = cons + cc; controlCons = controlCons + cc;
                    end
                    if ~alive(u), break; end
                end
                if ~alive(u), break; end
                cidx = find(alive(nbu));
                if isempty(cidx)
                    voidDrop = voidDrop + pl;
                    break;
                end
            end
            % next-hop decision
            switch pid
                case 1   % EER-RL: neighbour with the highest Q-value
                    qc = Q(nbu(cidx));
                    [~, m] = max(qc);
                case 2   % EER-DRL: epsilon-greedy on Q(u, .)
                    if rand < epsT
                        m = randi(numel(cidx));
                    else
                        [~, m] = max(Qd{u}(cidx));
                    end
                case 3   % EER-AC
                    gu = min(max(E(u)/ebar0, eMin)^(-kap), gmx);
                    if heuristic
                        vc = nbu(cidx);
                        progress = max(dB(u) - dB(vc), 1e-9);
                        if P.status.charge && strcmpi(P.status.heurMode, 'periodic')
                            energyForChoice = cachedE(vc);
                        else
                            energyForChoice = E(vc);
                        end
                        scarcity = max(energyForChoice./E0(vc), P.heur.epsEnergy);
                        hcost = (eTxNb{u}(cidx) + eRx./scarcity.')./progress.';
                        [~, m] = min(hcost);
                    elseif greedy || boltz
                        vc = nbu(cidx);
                        gv = min(max(E(vc)/ebar0, eMin).^(-kap), gmx);  gv = gv(:).';
                        Vv = V(vc);  Vv = Vv(:).';
                        q  = -(eTxNbN{u}(cidx)*gu + erxN*gv) + gam*Vv;   % one-step look-ahead
                    end
                    if heuristic
                        % The energy-per-progress rule above has selected m.
                    elseif greedy
                        [~, m] = max(q);
                    else
                        thu = th{u};
                        if boltz
                            h = betaQ*q + thu(cidx);      % critic-informed actor
                        else
                            h = thu(cidx);                % tabular actor
                        end
                        h   = h - max(h);
                        pz  = exp(h);     pz = pz/sum(pz);
                        m   = find(cumsum(pz) >= rand, 1);
                        if isempty(m), m = numel(pz); end
                    end
            end
            j = cidx(m);  v = nbu(j);
            if pid == 3
                gv1 = min(max(E(v)/ebar0, eMin)^(-kap), gmx);
                cst = eTxNbN{u}(j)*gu + erxN*gv1;              % normalised hop cost
            end
            % transmit
            c = eTxNb{u}(j);
            if E(u) < c
                cons = cons + E(u);  E(u) = 0;  alive(u) = false;
                break;
            end
            E(u) = E(u) - c;  cons = cons + c;  txd(u) = true;
            % receive
            if E(v) < eRx
                cons = cons + E(v);  E(v) = 0;  alive(v) = false;
                if pid == 2
                    qo = Qd{u}(j);  tdSum = tdSum + abs(vpen - qo);  tdN = tdN + 1;
                    Qd{u}(j) = qo + alD*(vpen - qo);
                elseif pid == 3
                    dl = -cFail - V(u);
                    relSum = relSum + abs(dl)/max(abs(V(u)), 1e-3);
                    V(u) = V(u) + aC*dl;  tdSum = tdSum + abs(dl);  tdN = tdN + 1;
                    if learnActor
                        upd = -pz;  upd(m) = upd(m) + 1;
                        thu(cidx) = min(max(thu(cidx) + aA*dl*upd, -thMax), thMax);
                        th{u} = thu;
                    end
                end
                break;
            end
            E(v) = E(v) - eRx;  cons = cons + eRx;
            relayCnt(v) = relayCnt(v) + 1;
            statusReady = true;
            if pid == 3 && ~heuristic && P.status.charge
                % The selected receiver returns its critic and energy in
                % an ACK payload; both radio endpoints pay immediately.
                b = P.status.actorBits;
                txCost = b*(P.Eelec + P.Eamp*D(u,v)^2);
                [E, alive, cc, okTx] = spend(E, alive, v, txCost);
                cons = cons + cc; controlCons = controlCons + cc;
                statusReady = okTx;
                if okTx
                    tr.chargedStatusBits(t) = tr.chargedStatusBits(t) + b;
                    tr.chargedStatusMessages(t) = tr.chargedStatusMessages(t) + 1;
                    [E, alive, cc, okRx] = spend(E, alive, u, b*P.Eelec);
                    cons = cons + cc; controlCons = controlCons + cc;
                    statusReady = okRx;
                end
            end
            if pid == 3 && ~heuristic
                % Counterfactual 8-byte value+energy status payloads. The
                % actor needs only the selected neighbor's status; a fresh
                % greedy look-ahead needs one status per live candidate.
                % This counterfactual trace excludes common ACK framing;
                % the optional experiment charges selected status above.
                vc = nbu(cidx);
                statusJ = 64*(2*P.Eelec + P.Eamp*D(u,vc).^2);
                tr.statusDecisions(t) = tr.statusDecisions(t) + 1;
                tr.statusCandidates(t) = tr.statusCandidates(t) + numel(cidx);
                tr.statusEnergyActor(t) = tr.statusEnergyActor(t) + statusJ(m);
                tr.statusEnergyGreedy(t) = tr.statusEnergyGreedy(t) + sum(statusJ);
            end
            % learning update after a successful hop
            if pid == 2
                Rw = pT*(E(v)/Enorm(v)) + (1 - pT)*(-hopEst(v)/hmax);   % Eq. (3)
                if sinkAdj(v)
                    tgt = Rw + gmD*QdB(v);
                else
                    ca = alive(nb{v});
                    if any(ca)
                        qv  = Qd{v};
                        tgt = Rw + gmD*max(qv(ca));
                    else
                        tgt = vpen;
                    end
                end
                qo = Qd{u}(j);  tdSum = tdSum + abs(tgt - qo);  tdN = tdN + 1;
                Qd{u}(j) = qo + alD*(tgt - qo);
            elseif pid == 3 && ~heuristic && statusReady
                dl   = -cst + gam*V(v) - V(u);                  % TD error
                relSum = relSum + abs(dl)/max(abs(V(u)), 1e-3);
                V(u) = V(u) + aC*dl;                            % critic
                tdSum = tdSum + abs(dl);  tdN = tdN + 1;
                if learnActor                                   % actor
                    upd = -pz;  upd(m) = upd(m) + 1;            % grad log pi
                    thu(cidx) = thu(cidx) + aA*dl*upd;
                    if zeta > 0
                        Hs = -sum(pz.*log(pz + 1e-300));
                        thu(cidx) = thu(cidx) + aA*zeta*(-pz.*(log(pz + 1e-300) + Hs));
                    end
                    thu(cidx) = min(max(thu(cidx), -thMax), thMax);
                    th{u} = thu;
                end
            end
            u = v;  hops = hops + 1;
            if hops >= P.maxHops, break; end
        end
    end

    % EER-RL end-of-round Q update (reference code)
    if pid == 1
        if Emax0 > Emin0
            Rr = pr*(E - Emin0)/(Emax0 - Emin0) + (1 - pr)./hopEst;
        else
            Rr = (1 - pr)./hopEst;
        end
        up = txd & alive;
        Q(up) = Q(up) + P.rl.alpha*(Rr(up) + P.rl.gamma*Mprev - Q(up));
        Q(~alive) = -100;
    end

    % bookkeeping
    tr.alive(t) = sum(alive);   tr.Econs(t) = cons;   tr.gen(t) = gen;
    tr.chargedControlJ(t) = controlCons;
    tr.deliv(t) = deliv;        tr.pktBS(t) = pkt;    tr.nCH(t) = numel(chIdx);
    tr.nOrph(t) = numel(orph);  tr.void(t)  = voidDrop;
    tr.aliveSA(t) = sum(alive & sinkAdj);
    tr.hopSum(t) = hopSum;  tr.hopCnt(t) = hopCnt;
    if tdN > 0, tr.td(t) = tdSum/tdN; end
    if tdN > 0 && pid == 3, tr.tdRel(t) = relSum/tdN; end
    si = find(snapR == t);
    if ~isempty(si), snapE(:, si) = E; end
    if t == 1 || t == 1000
        head = zeros(N,1);
        head(jm(okm)) = chIdx(jc(okm));
        clusterSnap(end+1) = struct('round', t, 'isCH', isCH & alive, 'head', head); %#ok<AGROW>
    end
    if t == 1000, relay1000 = relayCnt; end
end

% snapshots requested after the network died stay at zero energy
R.proto      = proto;
R.N          = N;
R.topoSeed   = topo.seed;
R.simSeed    = simSeed;
R.params     = P;
R.tr         = tr;
R.lastRound  = lastRound;
R.snapRounds = snapR;
R.snapE      = snapE;
R.E0         = E0;
R.finalE     = E;
R.relayCnt   = relayCnt;
R.relay1000  = relay1000;
R.sinkAdj    = sinkAdj;
R.dB         = dB;
R.clusterSnap = clusterSnap;
R.nElect     = nElect;
R.runtime    = toc(tStart);
end

function [E, alive, cons, ok] = spend(E, alive, idx, c)
%SPEND  Vectorised energy deduction; nodes that cannot pay die (E = 0).
if isempty(idx)
    cons = 0;  ok = false(0,1);  return;
end
idx = idx(:);
if isscalar(c), c = c*ones(numel(idx),1); else, c = c(:); end
ok   = E(idx) >= c;
cons = sum(c(ok)) + sum(E(idx(~ok)));
E(idx(ok))  = E(idx(ok)) - c(ok);
E(idx(~ok)) = 0;
alive(idx(~ok)) = false;
end
