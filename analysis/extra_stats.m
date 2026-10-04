function extra_stats(resultsDir)
%EXTRA_STATS  Secondary statistics quoted in the text of the paper.
%   Writes <resultsDir>/extra_stats.csv with one row per quantity:
%   alive and sink-adjacent fractions at L80, share of losses due to routing
%   voids in the 50 rounds before L80, mean numbers of CHs and orphans in
%   rounds 1-500, Jain index over time, relative TD error of EER-AC by
%   window, mean simulation time, and orphans of the 10%-cap ablation.
if nargin < 1, resultsDir = 'results'; end
D = load_stage(resultsDir, 'main');
protos = {'EER-RL', 'EER-DRL', 'EER-AC'};
fid = fopen(fullfile(resultsDir, 'extra_stats.csv'), 'w');
fprintf(fid, 'quantity,N,protocol,value\n');
for N = [50 100 200 500]
    for p = 1:numel(protos)
        sel = D(strcmp({D.proto}, protos{p}) & [D.N] == N);
        fa = [];  fs = [];  vs = [];  ls = [];
        for e = sel
            L = e.S.L80;
            if isnan(L) || L < 50, continue; end
            fa(end+1) = e.tr.alive(L)/N;                                  %#ok<AGROW>
            fs(end+1) = e.tr.aliveSA(L)/max(e.tr.aliveSA(1), 1);          %#ok<AGROW>
            w = (L-49):L;  g = sum(e.tr.gen(w));  d = sum(e.tr.deliv(w));
            vs(end+1) = sum(e.tr.void(w))/max(g - d, 1);                  %#ok<AGROW>
            ls(end+1) = (g - d)/g;                                        %#ok<AGROW>
        end
        row(fid, 'alive_fraction_at_L80', N, protos{p}, mean(fa));
        row(fid, 'sinkadj_alive_fraction_at_L80', N, protos{p}, mean(fs));
        row(fid, 'void_share_of_losses_50r_before_L80', N, protos{p}, mean(vs));
        row(fid, 'lost_fraction_50r_before_L80', N, protos{p}, mean(ls));
        row(fid, 'mean_CHs_r1_500', N, protos{p}, mean(arrayfun(@(e) mean(e.tr.nCH(1:500)), sel)));
        row(fid, 'mean_orphans_r1_500', N, protos{p}, mean(arrayfun(@(e) mean(e.tr.nOrph(1:500)), sel)));
        row(fid, 'mean_sim_time_s', N, protos{p}, mean(arrayfun(@(e) e.S.runtime, sel)));
        row(fid, 'HND_minus_L80', N, protos{p}, mean(arrayfun(@(e) e.S.HND, sel)) - mean(arrayfun(@(e) e.S.L80, sel)));
        row(fid, 'alive_at_5000', N, protos{p}, mean(arrayfun(@(e) e.tr.alive(end), sel)));
        row(fid, 'delivered_per_round_r4951_5000', N, protos{p}, mean(arrayfun(@(e) mean(e.tr.deliv(4951:5000)), sel)));
        row(fid, 'delivery_ratio_r4501_5000', N, protos{p}, mean(arrayfun(@(e) sum(e.tr.deliv(4501:5000))/max(sum(e.tr.gen(4501:5000)),1), sel)));
        row(fid, 'L80_zero_count', N, protos{p}, sum(arrayfun(@(e) e.S.L80 == 0, sel)));
        sr = sel(1).extra.snapRounds;
        for c = 1:numel(sr)
            J = arrayfun(@(e) jain_index(e.extra.snapE(:,c)./e.extra.E0), sel);
            row(fid, sprintf('jain_round_%d', sr(c)), N, protos{p}, mean(J));
        end
    end
end
% relative TD error of EER-AC at N = 100
sel = D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100);
if isfield(sel(1).tr, 'tdRel')
    Y = zeros(numel(sel(1).tr.tdRel), numel(sel));
    for s = 1:numel(sel), Y(:,s) = sel(s).tr.tdRel; end
    win = {1:10, 11:100, 101:500, 501:1000, 1001:1500, 1501:2000, 2001:2500};
    for i = 1:numel(win)
        v = Y(win{i}, :);  v = v(~isnan(v));
        row(fid, sprintf('tdRel_median_r%d_%d', win{i}(1), win{i}(end)), 100, 'EER-AC', median(v));
    end
end
% orphans in the 10%-cap ablation
if exist(fullfile(resultsDir, 'ablation'), 'dir')
    Dab = load_stage(resultsDir, 'ablation');
    sel = Dab(strcmp({Dab.tag}, 'abl-cap10'));
    row(fid, 'ablation_cap10_mean_orphans_r1_500', 100, 'EER-AC', mean(arrayfun(@(e) mean(e.tr.nOrph(1:500)), sel)));
end
fclose(fid);
end

function row(fid, name, N, proto, v)
fprintf(fid, '%s,%d,%s,%.6g\n', name, N, proto, v);
end
