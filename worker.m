function worker(stage, workerId, nWorkers)
%WORKER  Run one share of an experiment stage.
%   WORKER('main', 1, 2) and WORKER('main', 2, 2) started in two separate
%   MATLAB/Octave sessions split the 'main' stage between them. Stages:
%   'tuning', 'main', 'ablation', 'sensitivity' (see MAKE_JOBS).
if nargin < 2, workerId = 1; end
if nargin < 3, nWorkers = 1; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'), fullfile(root, 'experiments'), fullfile(root, 'analysis'));
jobs = make_jobs(stage);
keepTraces = ~strcmpi(stage, 'tuning');
run_jobs(jobs, fullfile(root, 'results', lower(stage)), workerId, nWorkers, keepTraces);
end
