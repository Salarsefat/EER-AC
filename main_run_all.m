%MAIN_RUN_ALL  Reproduce the original simulations and numerical summaries.
%
%   Runs in MATLAB (R2016b or newer, no toolboxes) and GNU Octave (7 or
%   newer; results in the paper were produced with Octave 8.4.0).
%
%   One process needs several hours. To use several cores, start the same
%   stage in K separate sessions, e.g. for K = 2:
%       session 1: worker('main', 1, 2)
%       session 2: worker('main', 2, 2)
%   Finished runs are skipped, so any stage can be restarted.

root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'), fullfile(root, 'experiments'), fullfile(root, 'analysis'));

export_topologies(fullfile(root, 'data', 'topologies'));

worker('tuning');
select_tuned_params(fullfile(root, 'results'));

worker('main');
worker('ablation');
worker('sensitivity');

analyze_results(fullfile(root, 'results'), fullfile(root, 'tables'));
extra_stats(fullfile(root, 'results'));
run_diagnostics(fullfile(root, 'results'));
