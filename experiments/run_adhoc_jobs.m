function run_adhoc_jobs(workerId, nWorkers)
%RUN_ADHOC_JOBS  Reproducible additional comparisons for journal revision.
%   run_adhoc_jobs(1, 4) distributes a fixed job list over four workers.
%   Each run uses the same saved deployment and protocol random seed as the
%   original study. Files already present are skipped on restart.

if nargin < 1, workerId = 1; end
if nargin < 2, nWorkers = 1; end
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root, 'results', 'adhoc');
if ~exist(outDir, 'dir'), mkdir(outDir); end
tp = load(fullfile(root, 'results', 'tuned_params.mat'));
Pbase = default_params();
Pbase = apply_overrides(Pbase, 'EER-DRL', tp.drl);
Pbase = apply_overrides(Pbase, 'EER-AC', tp.ac);

jobs = {};
for N = [50 100 200 500]
    for s = 101:110
        jobs(end+1,:) = {'heuristic', N, s, 'EER-H', ''}; %#ok<AGROW>
    end
end
for s = 101:110
    jobs(end+1,:) = {'signal-actor', 100, s, 'EER-AC', ''}; %#ok<AGROW>
    jobs(end+1,:) = {'signal-greedy', 100, s, 'EER-AC', 'greedy'}; %#ok<AGROW>
    jobs(end+1,:) = {'abl200-greedy', 200, s, 'EER-AC', 'greedy'}; %#ok<AGROW>
    jobs(end+1,:) = {'abl200-sc', 200, s, 'EER-AC', 'sc'}; %#ok<AGROW>
end
for scenario = {'edge-sink', 'half-traffic', 'range25'}
    for s = 101:110
        for proto = {'EER-RL', 'EER-DRL', 'EER-AC', 'EER-H'}
            jobs(end+1,:) = {scenario{1}, 100, s, proto{1}, ''}; %#ok<AGROW>
        end
    end
end

for i = 1:size(jobs,1)
    if mod(i-1, nWorkers) ~= workerId-1, continue; end
    scenario = jobs{i,1}; N = jobs{i,2}; s = jobs{i,3};
    proto = jobs{i,4}; variant = jobs{i,5};
    f = fullfile(outDir, sprintf('%s_N%d_%s_s%d.mat', scenario, N, strrep(proto,'-',''), s));
    if exist(f, 'file'), continue; end
    P = Pbase;
    switch scenario
        case 'edge-sink', P.bs = [0 50];
        case 'half-traffic', P.trafficProb = 0.5;
        case 'range25', P.Rc = 25;
    end
    if strcmp(variant, 'greedy'), P.ac.policy = 'greedy'; end
    if strcmp(variant, 'sc'), P.ac.chScore = 'sc'; end
    topo = make_topology(N, s, P);
    R = simulate_protocol(topo, proto, P, 10000+s);
    S = summarize_run(R);
    job = struct('scenario',scenario,'N',N,'topoSeed',s,'simSeed',10000+s,...
                 'proto',proto,'variant',variant,'bs',P.bs,'Rc',P.Rc,...
                 'trafficProb',P.trafficProb);
    save(f, 'S', 'job', '-v7');
    fprintf('[%d/%d] %s N=%d %s seed=%d delivered=%d L80=%g (%.1fs)\n', ...
            workerId,nWorkers,scenario,N,proto,s,S.delivered,S.L80,S.runtime);
    fflush(stdout);
end
end
