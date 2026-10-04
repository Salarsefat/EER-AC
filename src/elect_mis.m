function isCH = elect_mis(score, eligible, adj, cap)
%ELECT_MIS  Score-ordered cluster-head election (maximal independent set).
%   isCH = ELECT_MIS(score, eligible, adj, cap) visits eligible nodes from the
%   highest to the lowest score. A node becomes cluster head (CH) unless a CH
%   already lies within communication range (adj). The loop stops after
%   'cap' CHs (use Inf for no cap).
%
%   In a real network this is the usual timer-based contention: each node
%   waits for a back-off that decreases with its score and declares itself
%   CH only if it has not heard a CH announcement in range. The result is
%   that every elected CH has the best score among the not-yet-covered nodes
%   of its neighbourhood, i.e. the "local maximum" rule of EER-DRL and the
%   separation rule of EER-RL.

N = numel(score);
isCH = false(N,1);
idx = find(eligible(:));
if isempty(idx), return; end
[~, o] = sort(score(idx), 'descend');
idx = idx(o);
covered = false(N,1);
nCH = 0;
for t = 1:numel(idx)
    i = idx(t);
    if ~covered(i)
        isCH(i) = true;
        covered(adj(:,i)) = true;
        covered(i) = true;
        nCH = nCH + 1;
        if nCH >= cap, break; end
    end
end
end
