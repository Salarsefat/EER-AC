function jobs = make_jobs(stage)
%MAKE_JOBS  Job lists of the study.
%   stage = 'tuning'      : validation seeds 1-5 (N=100) and 1-3 (N=200);
%                           the same 12-point grid for EER-DRL and EER-AC
%   stage = 'main'        : test seeds 101-110, N = 50/100/200/500,
%                           EER-RL, EER-DRL, EER-AC
%   stage = 'ablation'    : test seeds, N = 100, EER-AC variants
%   stage = 'sensitivity' : test seeds, N = 100, EER-AC with kappa and
%                           actor step size varied
%
%   Topology seed s gives deployment s; the protocol's own randomness uses
%   seed 10000 + s, identical for all protocols (paired comparison).

testSeeds = 101:110;
jobs = struct('proto', {}, 'N', {}, 'topoSeed', {}, 'simSeed', {}, 'ov', {}, 'tag', {});
switch lower(stage)
    case 'tuning'
        [grid, names] = tuning_grid();
        scale = {100, 1:5; 200, 1:3};
        for pr = {'EER-DRL', 'EER-AC'}
            for g = 1:numel(grid)
                for sc = 1:size(scale,1)
                    for s = scale{sc,2}
                        jobs(end+1) = mk(pr{1}, scale{sc,1}, s, grid{g}, ['tune-' names{g}]); %#ok<AGROW>
                    end
                end
            end
        end
    case 'main'
        for N = [100 50 200 500]
            for s = testSeeds
                for pr = {'EER-RL', 'EER-DRL', 'EER-AC'}
                    jobs(end+1) = mk(pr{1}, N, s, struct(), 'main'); %#ok<AGROW>
                end
            end
        end
    case 'ablation'
        v = {struct('policy', 'greedy'),        'abl-criticonly';
             struct('kappa', 0),                'abl-kappa0';
             struct('kappa', 0, 'kappaCH', 2),  'abl-kappa0route';
             struct('chScore', 'sc'),           'abl-scElection';
             struct('chRatio', 0.1),            'abl-cap10'};
        for i = 1:size(v,1)
            for s = testSeeds
                jobs(end+1) = mk('EER-AC', 100, s, v{i,1}, v{i,2}); %#ok<AGROW>
            end
        end
    case 'sensitivity'
        for kp = [0.5 1 3 4]
            for s = testSeeds
                jobs(end+1) = mk('EER-AC', 100, s, struct('kappa', kp), sprintf('sens-kappa%g', kp)); %#ok<AGROW>
            end
        end
        for aa = [0.01 0.2 0.5]
            for s = testSeeds
                jobs(end+1) = mk('EER-AC', 100, s, struct('alphaA', aa), sprintf('sens-alphaA%g', aa)); %#ok<AGROW>
            end
        end
    otherwise
        error('make_jobs:stage', 'Unknown stage %s', stage);
end
end

function jb = mk(proto, N, s, ov, tag)
jb = struct('proto', proto, 'N', N, 'topoSeed', s, 'simSeed', 10000 + s, 'ov', ov, 'tag', tag);
end
