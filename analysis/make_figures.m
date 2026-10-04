function make_figures(resultsDir, figDir)
%MAKE_FIGURES  Figures of the paper from the saved results (PDF + PNG).
%   MAKE_FIGURES('results', 'figures'). Works in MATLAB and GNU Octave.

if nargin < 1, resultsDir = 'results'; end
if nargin < 2, figDir = 'figures'; end
if ~exist(figDir, 'dir'), mkdir(figDir); end
if exist('OCTAVE_VERSION', 'builtin')
    try, graphics_toolkit('gnuplot'); catch, end %#ok<NOCOM>
end
P = default_params();
D = load_stage(resultsDir, 'main');
protos = {'EER-RL', 'EER-DRL', 'EER-AC'};
sty = styles();
Ns = [50 100 200 500];
T = P.maxRounds;
t = (1:T).';
lbl = {'(a)', '(b)', '(c)', '(d)'};
th_ = linspace(0, 2*pi, 200);
seed0 = 101;  N0 = 100;

% 1. topology
e = D(strcmp({D.proto}, 'EER-AC') & [D.N] == N0 & [D.seed] == seed0);
if ~isempty(e)
    topo = make_topology(N0, seed0, P);
    cs = e.extra.clusterSnap(1);
    f = newfig(3.4, 3.6);
    axes('Position', [0.14 0.25 0.82 0.72]);  hold on;  box on;
    plot(P.bs(1) + P.Rc*cos(th_), P.bs(2) + P.Rc*sin(th_), ':', 'Color', [0.4 0.4 0.4], 'LineWidth', 0.8);
    mem = find(cs.head > 0);
    for i = mem.'
        h = cs.head(i);
        plot([topo.x(i) topo.x(h)], [topo.y(i) topo.y(h)], '-', 'Color', [0.55 0.7 0.85], 'LineWidth', 0.6);
    end
    sa = e.extra.sinkAdj;
    ch = find(cs.isCH);
    oth = find(~cs.isCH & ~sa);
    h1 = plot(topo.x(oth), topo.y(oth), 'o', 'MarkerSize', 3, 'MarkerEdgeColor', [0.2 0.35 0.6], 'MarkerFaceColor', [0.75 0.85 0.95]);
    h2 = plot(topo.x(sa), topo.y(sa), '^', 'MarkerSize', 4, 'MarkerEdgeColor', [0.1 0.5 0.2], 'MarkerFaceColor', [0.6 0.85 0.6]);
    h3 = plot(topo.x(ch), topo.y(ch), 'o', 'MarkerSize', 6, 'MarkerEdgeColor', [0.75 0.1 0.1], 'LineWidth', 1.2, 'MarkerFaceColor', [1 0.8 0.8]);
    h4 = plot(P.bs(1), P.bs(2), 'p', 'MarkerSize', 10, 'MarkerEdgeColor', 'k', 'MarkerFaceColor', [1 0.85 0]);
    axis([0 100 0 100]);
    xlabel('x (m)');  ylabel('y (m)');
    style_axes();
    lg = legend([h1 h2 h3 h4], {'member', 'sink-adjacent', 'cluster head', 'base station'});
    set(lg, 'Position', [0.14 0.02 0.82 0.1], 'Orientation', 'horizontal', 'FontSize', 7);
    save_fig(f, fullfile(figDir, 'fig_topology'));
end

% 2. alive nodes
f = newfig(7.0, 4.4);
for n = 1:numel(Ns)
    grid_axes(2, 2, n);  hold on;  box on;
    hs = zeros(1, numel(protos));
    for p = 1:numel(protos)
        Y = traces(D, protos{p}, Ns(n), 'alive', T);
        hs(p) = band_plot(t, Y, sty(p));
    end
    xlim([0 T]);  ylim([0 Ns(n)*1.02]);
    xlabel('Round');  ylabel('Alive nodes');
    title(sprintf('%s N = %d', lbl{n}, Ns(n)));
    style_axes();
    if n == 1, legend(hs, protos, 'Location', 'southwest', 'FontSize', 7); end
end
save_fig(f, fullfile(figDir, 'fig_alive'));

% 3. delivery ratio over time
f = newfig(7.0, 4.4);
for n = 1:numel(Ns)
    grid_axes(2, 2, n);  hold on;  box on;
    hs = zeros(1, numel(protos));
    plot([0 T], [0.8 0.8], ':', 'Color', [0.4 0.4 0.4]);
    for p = 1:numel(protos)
        Dl = traces(D, protos{p}, Ns(n), 'deliv', T);
        Y  = moving_ratio(Dl, Ns(n)*ones(size(Dl)), 50);   % served fraction
        hs(p) = plot(t, mean(Y, 2), sty(p).ls, 'Color', sty(p).c, 'LineWidth', sty(p).lw);
    end
    xlim([0 T]);  ylim([0 1.05]);
    xlabel('Round');  ylabel('Served fraction of nodes');
    title(sprintf('%s N = %d', lbl{n}, Ns(n)));
    style_axes();
    if n == 1, legend(hs, protos, 'Location', 'northeast', 'FontSize', 7); end
end
save_fig(f, fullfile(figDir, 'fig_pdr'));

% 4. bar charts
f = newfig(7.0, 2.5);
items = {@(S) S.delivered/S.N, 'Delivered readings per node';
         @(S) S.L80,           'Service lifetime L_{80} (rounds)';
         @(S) S.EperReading,   'Energy per delivered reading (mJ)'};
for q = 1:size(items,1)
    grid_axes(1, 3, q);  hold on;  box on;
    Mu = zeros(numel(Ns), numel(protos));  Sd = Mu;
    for n = 1:numel(Ns)
        for p = 1:numel(protos)
            sel = D(strcmp({D.proto}, protos{p}) & [D.N] == Ns(n));
            v = arrayfun(@(e_) items{q,1}(e_.S), sel);
            v(isnan(v)) = T + 1;
            Mu(n,p) = mean(v);  Sd(n,p) = std(v);
        end
    end
    hb = grouped_bars(Mu, Sd, sty);
    set(gca, 'XTick', 1:numel(Ns), 'XTickLabel', arrayfun(@num2str, Ns, 'UniformOutput', false));
    ylim([0 1.4*max(Mu(:) + Sd(:))]);
    xlabel('Number of nodes N');  ylabel(items{q,2});
    title(lbl{q});
    style_axes();
    if q == 1, legend(hb, protos, 'Location', 'northwest', 'FontSize', 6); end
end
save_fig(f, fullfile(figDir, 'fig_bars'));

% 5. energy balance over time
f = newfig(7.0, 2.4);

Nb = [100 500];
for n = 1:numel(Nb)
    grid_axes(1, 2, n);  hold on;  box on;
    hs = zeros(1, numel(protos));
    for p = 1:numel(protos)
        sel = D(strcmp({D.proto}, protos{p}) & [D.N] == Nb(n));
        sr = sel(1).extra.snapRounds;
        J = zeros(numel(sel), numel(sr));
        for s = 1:numel(sel)
            for c = 1:numel(sr)
                J(s,c) = jain_index(sel(s).extra.snapE(:,c)./sel(s).extra.E0);
            end
        end
        for c = 1:numel(sr), ebar(sr(c), mean(J(:,c)), std(J(:,c)), 40); end
        hs(p) = plot(sr, mean(J, 1), [sty(p).ls 'o'], 'Color', sty(p).c, 'LineWidth', sty(p).lw, 'MarkerSize', 3, 'MarkerFaceColor', sty(p).c);
    end
    xlim([0 max(sr) + 100]);  ylim([0 1.02]);
    xlabel('Round');  ylabel('Jain index of E_i/E_i^0');
    title(sprintf('%s N = %d', lbl{n}, Nb(n)));
    style_axes();
    if n == 1, legend(hs, protos, 'Location', 'southwest', 'FontSize', 7); end
end
save_fig(f, fullfile(figDir, 'fig_balance'));

% 6. residual-energy maps
f = newfig(7.0, 2.5);
topo = make_topology(N0, seed0, P);
for p = 1:numel(protos)
    e = D(strcmp({D.proto}, protos{p}) & [D.N] == N0 & [D.seed] == seed0);
    if isempty(e), continue; end
    axes('Position', [0.06 + (p-1)*0.285, 0.17, 0.22, 0.72]);  hold on;  box on;
    ci = find(e.extra.snapRounds == 1000, 1);
    r = e.extra.snapE(:, ci)./e.extra.E0;
    dead = r <= 0;
    scatter(topo.x(~dead), topo.y(~dead), 16, r(~dead), 'filled');
    plot(topo.x(dead), topo.y(dead), 'kx', 'MarkerSize', 5, 'LineWidth', 1);
    plot(P.bs(1), P.bs(2), 'p', 'MarkerSize', 9, 'MarkerEdgeColor', 'k', 'MarkerFaceColor', [1 0.85 0]);
    plot(P.bs(1) + P.Rc*cos(th_), P.bs(2) + P.Rc*sin(th_), ':', 'Color', [0.4 0.4 0.4]);
    caxis([0 1]);  colormap(parula_like());
    axis([0 100 0 100]);
    title(sprintf('%s %s', lbl{p}, protos{p}));
    xlabel('x (m)');  if p == 1, ylabel('y (m)'); end
    style_axes();
end
cb = colorbar();
set(cb, 'Position', [0.875 0.17 0.016 0.72], 'FontSize', 7);
ylabel(cb, 'E_i/E_i^0 at round 1000');
save_fig(f, fullfile(figDir, 'fig_energymap'));

% 7. relative TD error of EER-AC
sel = D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100);
if ~isempty(sel) && isfield(sel(1).tr, 'tdRel')
    f = newfig(3.4, 2.4);
    axes('Position', [0.16 0.19 0.8 0.74]);  hold on;  box on;
    Y = zeros(T, numel(sel));
    for s = 1:numel(sel), Y(:,s) = sel(s).tr.tdRel(1:T); end
    Y = movmean_cols(Y, 25);
    good = sum(~isnan(Y), 2) >= numel(sel)/2;
    m = nanmean_rows(Y);  m(~good) = NaN;
    q1 = zeros(T,1);  q3 = q1;
    for i = 1:T
        v = Y(i, ~isnan(Y(i,:)));
        if numel(v) >= 2, v = sort(v); q1(i) = v(max(1, round(0.25*numel(v)))); q3(i) = v(max(1, round(0.75*numel(v)))); else, q1(i) = NaN; q3(i) = NaN; end
    end
    ok = good & ~isnan(q1);
    ii = find(ok);  ii = ii(1:5:end);
    patch([t(ii); flipud(t(ii))], [q1(ii); flipud(q3(ii))], sty(3).c, 'EdgeColor', 'none', 'FaceAlpha', 0.18);
    plot(t, m, '-', 'Color', sty(3).c, 'LineWidth', 1.2);
    set(gca, 'YScale', 'log');
    xlim([0 3000]);  ylim([1e-3 1]);
    xlabel('Round');  ylabel('Mean |\delta| / |V_i|');
    style_axes();
    save_fig(f, fullfile(figDir, 'fig_td'));
end

% 8. ablation
if exist(fullfile(resultsDir, 'ablation'), 'dir')
    Dab = load_stage(resultsDir, 'ablation');
    tags  = {'full', 'abl-criticonly', 'abl-kappa0route', 'abl-kappa0', 'abl-scElection', 'abl-cap10'};
    names = {'EER-AC (full)', 'critic only', '\kappa = 0 (hop)', '\kappa = 0 (hop + CH)', 'S_c election', '10% CH cap'};
    short = {'critic', '\kappa=0 hop', '\kappa=0 all', 'S_c', '10% cap'};
    cols = [0 0.447 0.698; 0.8 0.475 0.655; 0 0.62 0.451; 0.337 0.706 0.914; 0.835 0.369 0; 0.45 0.45 0.45];
    lss = {'-', '--', ':', '-.', ':', '--'};  lws = [1.8 1.2 1.3 1.2 1.4 1.2];
    f = newfig(7.0, 2.6);
    grid_axes(1, 2, 1);  hold on;  box on;
    hs = zeros(1, numel(tags));
    sets = cell(1, numel(tags));
    for i = 1:numel(tags)
        if i == 1
            sel = D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100);
        else
            sel = Dab(strcmp({Dab.tag}, tags{i}));
        end
        [~, o] = sort([sel.seed]);  sel = sel(o);  sets{i} = sel;
        Dl = zeros(T, numel(sel));
        for s = 1:numel(sel), Dl(:,s) = sel(s).tr.deliv(1:T); end
        Y = moving_ratio(Dl, 100*ones(size(Dl)), 50);     % served fraction, N = 100
        hs(i) = plot(t, mean(Y, 2), lss{i}, 'Color', cols(i,:), 'LineWidth', lws(i));
    end
    xlim([0 2500]);  ylim([0 1.05]);
    xlabel('Round');  ylabel('Served fraction of nodes');
    title('(a)');  style_axes();
    legend(hs, names, 'Location', 'southwest', 'FontSize', 6);
    % paired changes relative to the full protocol
    grid_axes(1, 2, 2);  hold on;  box on;
    fn = {@(S) S.delivered, @(S) S.L80, @(S) S.FND};
    mcol = [0 0.447 0.698; 0 0.62 0.451; 0.902 0.624 0];
    base = cell(1,3);
    for q = 1:3, base{q} = arrayfun(@(e_) fn{q}(e_.S), sets{1}); end
    nv = numel(tags) - 1;  w = 0.8/3;  hm = zeros(1,3);
    for i = 2:numel(tags)
        for q = 1:3
            v = arrayfun(@(e_) fn{q}(e_.S), sets{i});
            d = 100*(v - base{q})./base{q};
            xc = (i - 1) - 0.4 + w*(q - 0.5);
            hm(q) = patch(xc + 0.45*w*[-1 1 1 -1], [0 0 mean(d) mean(d)], mcol(q,:), 'EdgeColor', 'k', 'LineWidth', 0.4);
            ebar(xc, mean(d), std(d), 0.2*w);
        end
    end
    plot([0.5 nv + 0.5], [0 0], 'k-', 'LineWidth', 0.6);
    set(gca, 'XTick', 1:nv, 'XTickLabel', short);
    xlim([0.5 nv + 0.5]);
    ylabel('Paired change vs. full EER-AC (%)');  title('(b)');
    legend(hm, {'delivered', 'L_{80}', 'FND'}, 'Location', 'southwest', 'FontSize', 6);
    style_axes();
    save_fig(f, fullfile(figDir, 'fig_ablation'));
end

% 9. kappa sensitivity
if exist(fullfile(resultsDir, 'sensitivity'), 'dir') && exist('Dab', 'var')
    Dse = load_stage(resultsDir, 'sensitivity');
    kv = [0 0.5 1 2 3 4];
    src = {Dab(strcmp({Dab.tag}, 'abl-kappa0')), Dse(strcmp({Dse.tag}, 'sens-kappa0.5')), ...
           Dse(strcmp({Dse.tag}, 'sens-kappa1')), D(strcmp({D.proto}, 'EER-AC') & [D.N] == 100), ...
           Dse(strcmp({Dse.tag}, 'sens-kappa3')), Dse(strcmp({Dse.tag}, 'sens-kappa4'))};
    for i = 1:numel(src), [~, o] = sort([src{i}.seed]);  src{i} = src{i}(o); end
    fn = {@(S) S.delivered, @(S) S.L80, @(S) S.FND};
    yl = {'Delivered: change vs. \kappa = 2 (%)', 'L_{80}: change vs. \kappa = 2 (%)', 'FND: change vs. \kappa = 2 (%)'};
    mk = {'-o', '-s', '-d'};
    f = newfig(7.0, 2.4);
    for q = 1:3
        grid_axes(1, 3, q);  hold on;  box on;
        b = arrayfun(@(e_) fn{q}(e_.S), src{4});
        mu = zeros(size(kv));  sd = mu;
        for i = 1:numel(kv)
            v = arrayfun(@(e_) fn{q}(e_.S), src{i});
            d = 100*(v - b)./b;
            mu(i) = mean(d);  sd(i) = std(d);
            ebar(kv(i), mu(i), sd(i), 0.08);
        end
        plot([-0.3 4.3], [0 0], 'k:', 'LineWidth', 0.6);
        plot(kv, mu, mk{q}, 'Color', sty(3).c, 'LineWidth', 1.1, 'MarkerFaceColor', sty(3).c, 'MarkerSize', 4);
        xlim([-0.3 4.3]);
        xlabel('\kappa');  ylabel(yl{q});  title(lbl{q});  style_axes();
    end
    save_fig(f, fullfile(figDir, 'fig_kappa'));
end
close all;
end

function s = styles()
s(1).c = [0.45 0.45 0.45];  s(1).ls = '--';  s(1).lw = 1.2;   % EER-RL
s(2).c = [0.902 0.624 0];   s(2).ls = '-.';  s(2).lw = 1.3;   % EER-DRL
s(3).c = [0 0.447 0.698];   s(3).ls = '-';   s(3).lw = 1.6;   % EER-AC
end

function grid_axes(nr, nc, k)
% manual subplot with margins that keep labels inside the page
if nc == 3,  l = 0.075; r = 0.015; hg = 0.075; else, l = 0.07; r = 0.02; hg = 0.08; end
if nr == 2,  b = 0.09;  tp = 0.06; vg = 0.13; else, b = 0.19; tp = 0.1; vg = 0; end
w = (1 - l - r - (nc - 1)*hg)/nc;
h = (1 - b - tp - (nr - 1)*vg)/nr;
ci = mod(k - 1, nc);  ri = floor((k - 1)/nc);
axes('Position', [l + ci*(w + hg), 1 - tp - (ri + 1)*h - ri*vg, w, h]);
end

function Y = traces(D, proto, N, field, T)
sel = D(strcmp({D.proto}, proto) & [D.N] == N);
Y = zeros(T, numel(sel));
for s = 1:numel(sel)
    v = sel(s).tr.(field);
    Y(:,s) = double(v(1:T));
end
end

function h = band_plot(t, Y, st)
m = mean(Y, 2);  sd = std(Y, 0, 2);
lo = m - sd;  hi = m + sd;
ii = [1:10:numel(t), numel(t)];
patch([t(ii); flipud(t(ii))], [lo(ii); flipud(hi(ii))], st.c, 'EdgeColor', 'none', 'FaceAlpha', 0.15);
h = plot(t, m, st.ls, 'Color', st.c, 'LineWidth', st.lw);
end

function Y = moving_ratio(Dl, G, w)
cD = cumsum([zeros(1, size(Dl,2)); Dl]);
cG = cumsum([zeros(1, size(G,2)); G]);
T = size(Dl, 1);
Y = zeros(T, size(Dl,2));
for t = 1:T
    a = max(0, t - w);
    g = cG(t+1,:) - cG(a+1,:);
    d = cD(t+1,:) - cD(a+1,:);
    r = d./max(g, 1);
    r(g == 0) = 0;
    Y(t,:) = r;
end
end

function m = nanmean_rows(Y)
m = zeros(size(Y,1), 1);
for i = 1:size(Y,1)
    v = Y(i, ~isnan(Y(i,:)));
    if isempty(v), m(i) = NaN; else, m(i) = mean(v); end
end
end

function Y = movmean_cols(Y, w)
k = ones(w, 1)/w;
for c = 1:size(Y, 2)
    v = Y(:,c);  good = ~isnan(v);
    v(~good) = 0;
    num = conv(v, k, 'same');  den = conv(double(good), k, 'same');
    r = num./max(den, 1e-12);  r(den < 1e-9) = NaN;
    Y(:,c) = r;
end
end

function hb = grouped_bars(Mu, Sd, sty)
[ng, nb] = size(Mu);
w = 0.8/nb;
hb = zeros(1, nb);
for g = 1:ng
    for b = 1:nb
        xc = g - 0.4 + w*(b - 0.5);
        hb(b) = patch(xc + 0.45*w*[-1 1 1 -1], [0 0 Mu(g,b) Mu(g,b)], sty(b).c, 'EdgeColor', 'k', 'LineWidth', 0.4);
    end
end
for g = 1:ng
    for b = 1:nb
        xc = g - 0.4 + w*(b - 0.5);
        ebar(xc, Mu(g,b), Sd(g,b), 0.2*w);
    end
end
xlim([0.5 ng + 0.5]);
end

function ebar(x, y, e, w)
% portable error bar (MATLAB and Octave): vertical line with caps
plot([x x], [y - e, y + e], 'k-', 'LineWidth', 0.6);
plot([x - w, x + w], [y - e, y - e], 'k-', 'LineWidth', 0.6);
plot([x - w, x + w], [y + e, y + e], 'k-', 'LineWidth', 0.6);
end

function cm = parula_like()
% perceptually ordered blue-to-yellow map (no toolbox needed)
a = [0.2081 0.1663 0.5292; 0.0282 0.4518 0.8659; 0.0383 0.6212 0.7580;
     0.3718 0.7438 0.5302; 0.8165 0.7339 0.2386; 0.9763 0.9831 0.0538];
x = linspace(0, 1, size(a,1));  xi = linspace(0, 1, 64);
cm = [interp1(x, a(:,1), xi).', interp1(x, a(:,2), xi).', interp1(x, a(:,3), xi).'];
end

function f = newfig(w, h)
f = figure('Visible', 'off', 'Units', 'inches', 'Position', [1 1 w h]);
set(f, 'PaperUnits', 'inches', 'PaperPosition', [0 0 w h], 'PaperSize', [w h]);
end

function style_axes()
set(gca, 'FontSize', 7, 'LineWidth', 0.6);
end

function save_fig(f, base)
print(f, [base '.pdf'], '-dpdf');
print(f, [base '.png'], '-dpng', '-r200');
close(f);
end
