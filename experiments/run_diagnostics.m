function run_diagnostics(resultsDir)
%RUN_DIAGNOSTICS  Why does the reimplemented EER-DRL trail EER-RL at N=200?
%   Runs on the N = 200 validation deployments (seeds 1-3) only:
%     EER-DRL as tuned; without exploration floor (epsEnd -> 0.001); with
%     residual energy relative to the mean initial energy; EER-RL; EER-AC.
%   Prints delivered readings, FND and the mean number of hops of routed
%   CH/orphan packets delivered in rounds 1-1000, and writes
%   <resultsDir>/diagnostics.csv.
if nargin < 1, resultsDir = 'results'; end
P = default_params();
tp = load(fullfile(resultsDir, 'tuned_params.mat'));
P = apply_overrides(P, 'EER-DRL', tp.drl);
P = apply_overrides(P, 'EER-AC',  tp.ac);
cfg = {'EER-DRL', struct(),                        'EER-DRL (tuned)';
       'EER-DRL', struct('epsEnd', 0.001),         'EER-DRL, no exploration floor';
       'EER-DRL', struct('energyNorm', 'mean'),    'EER-DRL, absolute residual energy';
       'EER-RL',  struct(),                        'EER-RL';
       'EER-AC',  struct(),                        'EER-AC'};
fid = fopen(fullfile(resultsDir, 'diagnostics.csv'), 'w');
fprintf(fid, 'configuration,delivered,FND,mean_hops_r1_1000\n');
for c = 1:size(cfg,1)
    Q = apply_overrides(P, cfg{c,1}, cfg{c,2});
    dv = [];  fn = [];  hs = 0;  hc = 0;
    for s = 1:3
        R = simulate_protocol(make_topology(200, s, Q), cfg{c,1}, Q, 10000 + s);
        S = summarize_run(R);
        dv(end+1) = S.delivered;  fn(end+1) = S.FND; %#ok<AGROW>
        hs = hs + sum(R.tr.hopSum(1:1000));  hc = hc + sum(R.tr.hopCnt(1:1000));
    end
    fprintf('%-36s delivered %8.1f k  FND %6.0f  hops %.2f\n', cfg{c,3}, mean(dv)/1e3, mean(fn), hs/hc);
    fprintf(fid, '"%s",%.1f,%.1f,%.3f\n', cfg{c,3}, mean(dv), mean(fn), hs/hc);
end
fclose(fid);
end
