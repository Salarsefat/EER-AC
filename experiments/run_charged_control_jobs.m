function run_charged_control_jobs(workerId, nWorkers, N)
%RUN_CHARGED_CONTROL_JOBS Paired battery-charged signaling sensitivity.
% Seeds 101:110 are original test deployments; 201:210 are unused replication
% deployments. This is a radio-energy experiment, not a packet/MAC simulator.
if nargin < 1, workerId = 1; end
if nargin < 2, nWorkers = 1; end
if nargin < 3, N = 100; end
if ~ismember(N, [100 200]), error('N must be 100 or 200'); end
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root, 'results', 'adhoc', 'control_charged');
if ~exist(outDir, 'dir'), mkdir(outDir); end
tp = load(fullfile(root, 'results', 'tuned_params.mat'));
Pbase = default_params();
Pbase = apply_overrides(Pbase, 'EER-AC', tp.ac);
Pbase.status.charge = true;
jobs = {'EER-AC','fresh'; 'EER-H','fresh'; 'EER-H','periodic'};
if N == 100, seeds = [101:110 201:210]; else, seeds = 101:110; end
for ii = 1:numel(seeds)
    if mod(ii-1, nWorkers) ~= workerId-1, continue; end
    seed = seeds(ii);
    topo = make_topology(N, seed, Pbase);
    for j = 1:size(jobs,1)
        proto = jobs{j,1}; mode = jobs{j,2};
        f = fullfile(outDir, sprintf('%s_%s_N%d_s%d.mat', ...
            strrep(proto,'-',''), mode, N, seed));
        if exist(f,'file'), continue; end
        P = Pbase;
        P.status.heurMode = mode;
        R = simulate_protocol(topo, proto, P, 10000+seed);
        S = summarize_run(R);
        energyError = abs(sum(R.E0)-sum(R.finalE)-S.Etotal);
        assert(energyError < 1e-8);
        assert(all(R.finalE >= -1e-10));
        job = struct('proto',proto,'statusMode',mode,'N',N, ...
            'topoSeed',seed,'simSeed',10000+seed, ...
            'status',P.status,'energyError',energyError);
        tr = R.tr; E0 = R.E0; finalE = R.finalE;
        save(f,'S','job','tr','E0','finalE','-v7');
        fprintf('worker %d %s %s seed %d delivered %d L80 %.0f control %.3f J bytes %.0f (%.1fs)\n', ...
            workerId,proto,mode,seed,S.delivered,S.L80, ...
            S.chargedControlJ,S.chargedStatusBytes,S.runtime);
        fflush(stdout);
    end
end
end
