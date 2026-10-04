function run_jobs(jobs, outDir, workerId, nWorkers, keepTraces)
%RUN_JOBS  Execute simulation jobs, one result file per job.
%   RUN_JOBS(jobs, outDir, workerId, nWorkers, keepTraces) runs every job
%   whose index satisfies mod(i-1, nWorkers) == workerId-1, so several
%   MATLAB/Octave processes can share a job list. Finished jobs (result file
%   present) are skipped, which makes the run restartable.
%
%   jobs(i) fields: proto, N, topoSeed, simSeed, ov (overrides), tag
%   Each result file holds S (metrics from SUMMARIZE_RUN), job, and, when
%   keepTraces is true, a compact copy of the per-round traces.

if nargin < 3 || isempty(workerId), workerId = 1; end
if nargin < 4 || isempty(nWorkers), nWorkers = 1; end
if nargin < 5, keepTraces = false; end
if ~exist(outDir, 'dir'), mkdir(outDir); end
P0 = default_params();
if exist(fullfile(outDir, '..', 'tuned_params.mat'), 'file')
    tp = load(fullfile(outDir, '..', 'tuned_params.mat'));
    P0 = apply_overrides(P0, 'EER-DRL', tp.drl);
    P0 = apply_overrides(P0, 'EER-AC',  tp.ac);
end
for i = 1:numel(jobs)
    if mod(i - 1, nWorkers) ~= workerId - 1, continue; end
    jb = jobs(i);
    f = fullfile(outDir, sprintf('%s_N%d_%s_s%d.mat', jb.tag, jb.N, strrep(jb.proto, '-', ''), jb.topoSeed));
    if exist(f, 'file'), continue; end
    P = apply_overrides(P0, jb.proto, jb.ov);
    topo = make_topology(jb.N, jb.topoSeed, P);
    R = simulate_protocol(topo, jb.proto, P, jb.simSeed);
    S = summarize_run(R);
    job = jb; %#ok<NASGU>
    if keepTraces
        tr = R.tr; %#ok<NASGU>
        extra.snapE = R.snapE;  extra.snapRounds = R.snapRounds;
        extra.E0 = R.E0;  extra.relay1000 = R.relay1000;  extra.sinkAdj = R.sinkAdj;
        extra.dB = R.dB;  extra.clusterSnap = R.clusterSnap;  extra.finalE = R.finalE; %#ok<STRNU>
        save(f, 'S', 'job', 'tr', 'extra', '-v7');
    else
        save(f, 'S', 'job', '-v7');
    end
    fprintf('[w%d] %s N=%d %s seed=%d  deliv=%d HND=%g L80=%g (%.1fs)\n', workerId, jb.tag, ...
        jb.N, jb.proto, jb.topoSeed, S.delivered, S.HND, S.L80, S.runtime);
end
end
