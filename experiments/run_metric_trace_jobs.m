function run_metric_trace_jobs(workerId, nWorkers)
% Reproduce the ten original EER-H N=100 runs with per-round delivery traces.
if nargin < 1, workerId = 1; end
if nargin < 2, nWorkers = 1; end
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root, 'results', 'adhoc', 'metric_traces');
if ~exist(outDir, 'dir'), mkdir(outDir); end
tp = load(fullfile(root, 'results', 'tuned_params.mat'));
P = default_params();
P = apply_overrides(P, 'EER-DRL', tp.drl);
P = apply_overrides(P, 'EER-AC', tp.ac);
for seed = 101:110
    if mod(seed - 101, nWorkers) ~= workerId - 1, continue; end
    outFile = fullfile(outDir, sprintf('heuristic_trace_N100_EERH_s%d.mat', seed));
    if exist(outFile, 'file'), continue; end
    oldFile = fullfile(root, 'results', 'adhoc', ...
                       sprintf('heuristic_N100_EERH_s%d.mat', seed));
    previous = load(oldFile);
    topo = make_topology(100, seed, P);
    R = simulate_protocol(topo, 'EER-H', P, 10000 + seed);
    S = summarize_run(R);
    assert(S.delivered == previous.S.delivered && S.L80 == previous.S.L80, ...
           'EER-H rerun differs from the saved main comparison');
    tr = R.tr;
    job = previous.job;
    save(outFile, 'tr', 'S', 'job', '-v7');
    fprintf('EER-H seed %d matched: %d readings, L80 %g\n', ...
            seed, S.delivered, S.L80);
    fflush(stdout);
end
end
