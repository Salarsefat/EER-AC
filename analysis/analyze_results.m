function A = analyze_results(resultsDir, tablesDir)
%ANALYZE_RESULTS  Summary statistics, paired tests and LaTeX tables.
%   A = ANALYZE_RESULTS('results', 'tables') reads the 'main', 'ablation'
%   and 'sensitivity' stages and writes:
%     results/main_summary.csv   mean/std per scale, protocol, metric
%     results/main_stats.csv     EER-AC vs baselines: change and exact
%                                Wilcoxon signed-rank p (paired by seed)
%     results/ablation_summary.csv, results/sensitivity_summary.csv
%     tables/tab_main.tex, tab_gain.tex, tab_ablation.tex, tab_sens.tex
%   Rounds that were not reached within the horizon (NaN) are censored at
%   P.maxRounds + 1 for averaging and testing and flagged in the tables.

if nargin < 1, resultsDir = 'results'; end
if nargin < 2, tablesDir = 'tables'; end
if ~exist(tablesDir, 'dir'), mkdir(tablesDir); end
P = default_params();
cens = P.maxRounds + 1;

M = metric_defs();
protos = {'EER-RL', 'EER-DRL', 'EER-AC'};
Ns = [50 100 200 500];

% main
D = load_stage(resultsDir, 'main');
A.main = struct();
fid = fopen(fullfile(resultsDir, 'main_summary.csv'), 'w');
fprintf(fid, 'N,protocol,metric,mean,std,n,censored\n');
fs = fopen(fullfile(resultsDir, 'main_stats.csv'), 'w');
fprintf(fs, 'N,metric,comparison,mean_proposed,mean_baseline,change_pct,p_wilcoxon,wins_of_10\n');
for N = Ns
    for p = 1:numel(protos)
        sel = D(strcmp({D.proto}, protos{p}) & [D.N] == N);
        [~, o] = sort([sel.seed]);  sel = sel(o);
        for m = 1:size(M,1)
            [v, nc] = metric_values(sel, M{m,2}, cens);
            A.main.(key(N, protos{p})).(M{m,1}) = v;
            A.main.(key(N, protos{p})).([M{m,1} '_cens']) = nc;
            fprintf(fid, '%d,%s,%s,%.6g,%.6g,%d,%d\n', N, protos{p}, M{m,1}, mean(v), std(v), numel(v), nc);
        end
        A.main.(key(N, protos{p})).seeds = [sel.seed];
    end
    for b = {'EER-DRL', 'EER-RL'}
        for m = 1:size(M,1)
            va = A.main.(key(N, 'EER-AC')).(M{m,1});
            vb = A.main.(key(N, b{1})).(M{m,1});
            pv = signrank_exact(va, vb);
            ch = 100*(mean(va) - mean(vb))/abs(mean(vb));
            if M{m,3} > 0, wins = sum(va > vb); else, wins = sum(va < vb); end
            A.stats.(key(N, b{1})).(M{m,1}) = [ch pv wins];
            fprintf(fs, '%d,%s,EER-AC vs %s,%.6g,%.6g,%.2f,%.4g,%d\n', N, M{m,1}, b{1}, mean(va), mean(vb), ch, pv, wins);
        end
    end
end
fclose(fid);  fclose(fs);
write_main_table(A, M, protos, Ns, fullfile(tablesDir, 'tab_main.tex'));
write_gain_table(A, Ns, fullfile(tablesDir, 'tab_gain.tex'));

% ablation
if exist(fullfile(resultsDir, 'ablation'), 'dir')
    Dab = load_stage(resultsDir, 'ablation');
    full = D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100);
    variants = {'main', 'EER-AC (full)';
                'abl-criticonly', 'Critic only (greedy look-ahead, no actor)';
                'abl-kappa0', 'Energy-agnostic costs ($\kappa=0$ in hop and CH cost)';
                'abl-kappa0route', 'Energy-agnostic hop cost ($\kappa=0$ in hop cost only)';
                'abl-scElection', 'CH election with $S_c$ of EER-DRL';
                'abl-cap10', 'CH cap of 10\%'};
    A.abl = cell(size(variants,1), 1);
    fa = fopen(fullfile(resultsDir, 'ablation_summary.csv'), 'w');
    fprintf(fa, 'variant,metric,mean,std,p_vs_full\n');
    vf = [];
    for i = 1:size(variants,1)
        if i == 1, sel = full; else, sel = Dab(strcmp({Dab.tag}, variants{i,1})); end
        [~, o] = sort([sel.seed]);  sel = sel(o);
        for m = 1:size(M,1)
            v = metric_values(sel, M{m,2}, cens);
            A.abl{i}.(M{m,1}) = v;
            if i == 1, pv = NaN; else, pv = signrank_exact(v, A.abl{1}.(M{m,1})); end
            fprintf(fa, '%s,%s,%.6g,%.6g,%.4g\n', variants{i,1}, M{m,1}, mean(v), std(v), pv);
        end
    end
    fclose(fa);
    write_ablation_table(A, variants, fullfile(tablesDir, 'tab_ablation.tex'));
end

% sensitivity
if exist(fullfile(resultsDir, 'sensitivity'), 'dir')
    Dse = load_stage(resultsDir, 'sensitivity');
    full = D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100);
    kap0 = [];
    if exist('Dab', 'var'), kap0 = Dab(strcmp({Dab.tag}, 'abl-kappa0')); end
    rows = {};
    rows(end+1,:) = {'kappa', 0,   kap0};
    rows(end+1,:) = {'kappa', 0.5, Dse(strcmp({Dse.tag}, 'sens-kappa0.5'))};
    rows(end+1,:) = {'kappa', 1,   Dse(strcmp({Dse.tag}, 'sens-kappa1'))};
    rows(end+1,:) = {'kappa', 2,   full};
    rows(end+1,:) = {'kappa', 3,   Dse(strcmp({Dse.tag}, 'sens-kappa3'))};
    rows(end+1,:) = {'kappa', 4,   Dse(strcmp({Dse.tag}, 'sens-kappa4'))};
    rows(end+1,:) = {'alphaA', 0.01, Dse(strcmp({Dse.tag}, 'sens-alphaA0.01'))};
    rows(end+1,:) = {'alphaA', 0.05, full};
    rows(end+1,:) = {'alphaA', 0.2,  Dse(strcmp({Dse.tag}, 'sens-alphaA0.2'))};
    rows(end+1,:) = {'alphaA', 0.5,  Dse(strcmp({Dse.tag}, 'sens-alphaA0.5'))};
    fe = fopen(fullfile(resultsDir, 'sensitivity_summary.csv'), 'w');
    fprintf(fe, 'parameter,value,metric,mean,std,n\n');
    A.sens = rows;
    for i = 1:size(rows,1)
        sel = rows{i,3};
        if isempty(sel), continue; end
        for m = 1:size(M,1)
            v = metric_values(sel, M{m,2}, cens);
            fprintf(fe, '%s,%g,%s,%.6g,%.6g,%d\n', rows{i,1}, rows{i,2}, M{m,1}, mean(v), std(v), numel(v));
        end
    end
    fclose(fe);
    write_sens_table(rows, M, cens, fullfile(tablesDir, 'tab_sens.tex'));
end
end

function M = metric_defs()
% name, extractor, direction (+1 higher is better, -1 lower is better)
M = {'FND',       @(S) S.FND,            +1;
     'HND',       @(S) S.HND,            +1;
     'L80',       @(S) S.L80,            +1;
     'L50',       @(S) S.L50,            +1;
     'Delivered', @(S) S.delivered/1e3,  +1;
     'PDR',       @(S) S.PDR,            +1;
     'EperRead',  @(S) S.EperReading,    -1;
     'Jain1000',  @(S) S.jain1000,       +1;
     'Alive1000', @(S) S.aliveAt(1),     +1;
     'Alive2500', @(S) S.aliveAt(3),     +1;
     'Alive5000', @(S) S.aliveAt(6),     +1;
     'PktBS',     @(S) S.pktBS/1e3,      +1;
     'nElect',    @(S) S.nElect,         -1};
end

function [v, nc] = metric_values(sel, f, cens)
v = zeros(1, numel(sel));
for i = 1:numel(sel), v(i) = f(sel(i).S); end
nc = sum(isnan(v));
v(isnan(v)) = cens;
end

function k = key(N, proto)
k = sprintf('N%d_%s', N, strrep(proto, '-', ''));
end

function s = pm(v, fmt)
s = sprintf(['%' fmt ' $\\pm$ %' fmt], mean(v), std(v));
end

function write_main_table(A, M, protos, Ns, file)
cols = {'FND', '.0f'; 'HND', '.0f'; 'L80', '.0f'; 'Delivered', '.1f'; 'PDR', '.3f'; 'EperRead', '.3f'; 'Jain1000', '.3f'};
dir_ = containers.Map(M(:,1), M(:,3));
fid = fopen(file, 'w');
fprintf(fid, '%% generated by analyze_results.m -- do not edit\n');
for N = Ns
    fprintf(fid, '\\multicolumn{8}{l}{\\textit{N = %d nodes}}\\\\\n', N);
    best = zeros(1, size(cols,1));
    for c = 1:size(cols,1)
        mv = zeros(1, numel(protos));
        for p = 1:numel(protos), mv(p) = mean(A.main.(key(N, protos{p})).(cols{c,1})); end
        if dir_(cols{c,1}) > 0, [~, best(c)] = max(mv); else, [~, best(c)] = min(mv); end
    end
    for p = 1:numel(protos)
        fprintf(fid, '%s', protos{p});
        for c = 1:size(cols,1)
            v = A.main.(key(N, protos{p})).(cols{c,1});
            s = pm(v, cols{c,2});
            if A.main.(key(N, protos{p})).([cols{c,1} '_cens']) > 0, s = [s '$^{\ddagger}$']; end
            if best(c) == p, s = ['\textbf{' s '}']; end
            fprintf(fid, ' & %s', s);
        end
        fprintf(fid, '\\\\\n');
    end
    if N ~= Ns(end), fprintf(fid, '\\midrule\n'); end
end
fclose(fid);
end

function write_gain_table(A, Ns, file)
cols = {'FND', 'HND', 'L80', 'Delivered', 'EperRead'};
fid = fopen(file, 'w');
fprintf(fid, '%% generated by analyze_results.m -- do not edit\n');
for b = {'EER-DRL', 'EER-RL'}
    fprintf(fid, '\\multicolumn{6}{l}{\\textit{EER-AC vs %s}}\\\\\n', b{1});
    for N = Ns
        fprintf(fid, '%d', N);
        for c = 1:numel(cols)
            r = A.stats.(key(N, b{1})).(cols{c});
            fprintf(fid, ' & $%+.1f$\\%% (%s; %d/10)', r(1), pfmt(r(2)), r(3));
        end
        fprintf(fid, '\\\\\n');
    end
    if strcmp(b{1}, 'EER-DRL'), fprintf(fid, '\\midrule\n'); end
end
fclose(fid);
end

function s = pfmt(p)
if p < 0.001, s = '$p<0.001$'; else, s = sprintf('$p=%.3f$', p); end
end

function write_ablation_table(A, variants, file)
cols = {'FND', '.0f'; 'HND', '.0f'; 'L80', '.0f'; 'Delivered', '.1f'; 'EperRead', '.3f'; 'nElect', '.0f'};
fid = fopen(file, 'w');
fprintf(fid, '%% generated by analyze_results.m -- do not edit\n');
for i = 1:size(variants,1)
    fprintf(fid, '%s', variants{i,2});
    for c = 1:size(cols,1)
        v = A.abl{i}.(cols{c,1});
        s = pm(v, cols{c,2});
        if i > 1 && signrank_exact(v, A.abl{1}.(cols{c,1})) < 0.05, s = [s '$^{*}$']; end
        fprintf(fid, ' & %s', s);
    end
    fprintf(fid, '\\\\\n');
    if i == 1, fprintf(fid, '\\midrule\n'); end
end
fclose(fid);
end

function write_sens_table(rows, M, cens, file)
fid = fopen(file, 'w');
fprintf(fid, '%% generated by analyze_results.m -- do not edit\n');
f = containers.Map(M(:,1), M(:,2));
for i = 1:size(rows,1)
    sel = rows{i,3};
    if isempty(sel), continue; end
    if strcmp(rows{i,1}, 'kappa'), nm = '$\kappa$'; else, nm = '$\alpha_a$'; end
    fprintf(fid, '%s & %g', nm, rows{i,2});
    for c = {'FND', 'HND', 'L80', 'Delivered'}
        v = metric_values(sel, f(c{1}), cens);
        if strcmp(c{1}, 'Delivered'), fm = '.1f'; else, fm = '.0f'; end
        fprintf(fid, ' & %s', pm(v, fm));
    end
    fprintf(fid, '\\\\\n');
    if i == 6, fprintf(fid, '\\midrule\n'); end
end
fclose(fid);
end
