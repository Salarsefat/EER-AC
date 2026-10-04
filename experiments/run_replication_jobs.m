function run_replication_jobs(workerId, nWorkers)
%RUN_REPLICATION_JOBS  Fresh, frozen-parameter N=100 replication.
%   Seeds 201:210 were not used for tuning or the original comparisons.
%   Split by seed so each worker creates a topology CSV only once.
if nargin < 1, workerId = 1; end
if nargin < 2, nWorkers = 1; end
if workerId < 1 || workerId > nWorkers, error('Invalid worker index'); end

root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root, 'results', 'adhoc', 'replication');
topoDir = fullfile(root, 'data', 'topologies');
if ~exist(outDir, 'dir'), mkdir(outDir); end

tp = load(fullfile(root, 'results', 'tuned_params.mat'));
P = default_params();
P = apply_overrides(P, 'EER-DRL', tp.drl);
P = apply_overrides(P, 'EER-AC', tp.ac);
protocols = {'EER-RL', 'EER-DRL', 'EER-AC', 'EER-H'};

for seed = 201:210
    if mod(seed - 201, nWorkers) ~= workerId - 1, continue; end
    topoFile = fullfile(topoDir, sprintf('N100_seed%d.csv', seed));
    if ~exist(topoFile, 'file')
        topo = make_topology(100, seed, P);
        fid = fopen(topoFile, 'w');
        if fid < 0, error('Cannot write %s', topoFile); end
        fprintf(fid, 'id,x_m,y_m,E0_J\n');
        for i = 1:100
            fprintf(fid, '%d,%.17g,%.17g,%.17g\n', i, topo.x(i), topo.y(i), topo.E0(i));
        end
        fclose(fid);
    end
    topo = make_topology(100, seed, P);
    for p = 1:numel(protocols)
        proto = protocols{p};
        tag = strrep(proto, '-', '');
        outFile = fullfile(outDir, sprintf('replication_N100_%s_s%d.mat', tag, seed));
        if exist(outFile, 'file'), continue; end
        R = simulate_protocol(topo, proto, P, 10000 + seed);
        S = summarize_run(R);
        job = struct('N', 100, 'topoSeed', seed, 'simSeed', 10000 + seed, ...
                     'proto', proto, 'frozenTuning', tp);
        save(outFile, 'S', 'job', '-v7');
        fprintf('worker %d seed %d %s delivered %d L80 %.0f (%.1fs)\n', ...
                workerId, seed, proto, S.delivered, S.L80, S.runtime);
        fflush(stdout);
    end
end
end
