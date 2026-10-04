function S = summarize_run(R)
%SUMMARIZE_RUN  Scalar performance metrics of one simulation run.
%   FND / HND / LND : rounds at which the first node, half of the nodes and
%                     the last node die (NaN = not reached within the horizon)
%   aliveAt         : alive nodes at rounds S.aliveRounds
%   PDR             : readings delivered to the BS / readings sensed
%   EperReading     : energy spent per delivered reading [mJ]
%   L80 / L50       : service lifetime, last round at which the readings
%                     delivered over the preceding 50 rounds are still at
%                     least 80% / 50% of N readings per round
%   Tiso            : round at which every sink-adjacent node is dead
%   jain1000        : Jain's fairness index of residual-energy fractions
%                     E_i/E0_i over all nodes at round 1000 (dead = 0)

tr = R.tr;  N = R.N;
alive = tr.alive;
S.proto    = R.proto;
S.N        = N;
S.topoSeed = R.topoSeed;
S.FND = first_round(N - alive >= 1);
S.HND = first_round(alive <= N/2);
S.LND = first_round(alive == 0);
S.aliveRounds = [1000 2000 2500 3000 4000 5000];
S.aliveAt = zeros(1, numel(S.aliveRounds));
for i = 1:numel(S.aliveRounds)
    r = S.aliveRounds(i);
    if r <= numel(alive), S.aliveAt(i) = alive(r); else, S.aliveAt(i) = 0; end
end
% service lifetime: last round at which the readings delivered over the
% preceding 50 rounds still amount to >= 80% (50%) of what the full
% deployment of N nodes senses, i.e. >= 80% of the deployed nodes are still
% served; NaN if still above at the end of the horizon (censored).
% BS isolation: all sink-adjacent nodes dead.
w = 50;  T = numel(tr.gen);
cd = cumsum([0; tr.deliv]);
mr = zeros(T,1);                 % served fraction of the whole deployment
for t = 1:T
    a = max(0, t - w);
    mr(t) = (cd(t+1) - cd(a+1))/(N*(t - a));
end
S.L80  = last_round_above(mr, 0.8);
S.L50  = last_round_above(mr, 0.5);
if isfield(R, 'params') && isfield(R.params, 'trafficProb') && R.params.trafficProb < 1
    S.L80load = last_round_above(mr./R.params.trafficProb, 0.8);
else
    S.L80load = S.L80;
end
S.Tiso = first_round(tr.aliveSA == 0);
S.generated   = sum(tr.gen);
S.delivered   = sum(tr.deliv);
S.pktBS       = sum(tr.pktBS);
S.PDR         = S.delivered/max(S.generated, 1);
S.Etotal      = sum(tr.Econs);
S.EperReading = 1e3*S.Etotal/max(S.delivered, 1);
S.voidLoss    = sum(tr.void);
if isfield(tr, 'chargedControlJ')
    S.chargedControlJ = sum(tr.chargedControlJ);
    S.chargedStatusBytes = sum(tr.chargedStatusBits)/8;
    S.chargedStatusMessages = sum(tr.chargedStatusMessages);
    S.startupBytes = sum(tr.startupBits)/8;
end
if isfield(tr, 'statusDecisions')
    S.statusDecisions = sum(tr.statusDecisions);
    S.statusCandidates = sum(tr.statusCandidates);
    S.statusBytesActor = 8*S.statusDecisions;
    S.statusBytesGreedy = 8*S.statusCandidates;
    S.statusEnergyActor = sum(tr.statusEnergyActor);
    S.statusEnergyGreedy = sum(tr.statusEnergyGreedy);
end
S.nElect      = R.nElect;
ci = find(R.snapRounds == 1000, 1);
if isempty(ci)
    S.jain1000 = NaN;
else
    S.jain1000 = jain_index(R.snapE(:, ci)./R.E0);
end
S.runtime = R.runtime;
end

function r = first_round(mask)
r = find(mask, 1);
if isempty(r), r = NaN; end
end

function r = last_round_above(mr, thr)
r = find(mr >= thr, 1, 'last');
if isempty(r)
    r = 0;
elseif r == numel(mr)
    r = NaN;
end
end
