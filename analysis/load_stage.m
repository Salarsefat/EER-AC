function D = load_stage(resultsDir, stage)
%LOAD_STAGE  Load every result file of an experiment stage.
%   D = LOAD_STAGE('results', 'main') returns a struct array with fields
%   proto, N, seed, tag, S (metrics) and, when saved, tr and extra.
%   When the per-round traces were saved, the metrics are recomputed with
%   the current SUMMARIZE_RUN, so every table uses one metric definition.
d = dir(fullfile(resultsDir, lower(stage), '*.mat'));
D = struct('proto', {}, 'N', {}, 'seed', {}, 'tag', {}, 'S', {}, 'tr', {}, 'extra', {});
for i = 1:numel(d)
    L = load(fullfile(resultsDir, lower(stage), d(i).name));
    e.proto = L.job.proto;  e.N = L.job.N;  e.seed = L.job.topoSeed;  e.tag = L.job.tag;
    e.S = L.S;
    if isfield(L, 'tr'), e.tr = L.tr; else, e.tr = []; end
    if isfield(L, 'extra'), e.extra = L.extra; else, e.extra = []; end
    if ~isempty(e.tr) && ~isempty(e.extra)
        R = struct('tr', e.tr, 'N', L.S.N, 'proto', L.S.proto, 'topoSeed', L.S.topoSeed, ...
                   'snapRounds', e.extra.snapRounds, 'snapE', e.extra.snapE, 'E0', e.extra.E0, ...
                   'nElect', L.S.nElect, 'runtime', L.S.runtime);
        e.S = summarize_run(R);
    end
    D(end+1) = e; %#ok<AGROW>
end
end
