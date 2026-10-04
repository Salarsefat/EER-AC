function T = select_tuned_params(resultsDir)
%SELECT_TUNED_PARAMS  Pick, for EER-DRL and EER-AC separately, the grid
%   point that maximises the readings delivered to the BS on the validation
%   deployments. Each validation run is normalised by the best grid point
%   on the same deployment, so both scales weigh equally. Writes
%   <resultsDir>/tuned_params.mat and <resultsDir>/tuning_summary.csv.

if nargin < 1, resultsDir = 'results'; end
[grid, names] = tuning_grid();
d = dir(fullfile(resultsDir, 'tuning', '*.mat'));
rows = {};
for i = 1:numel(d)
    L = load(fullfile(d(i).folder, d(i).name));
    rows(end+1,:) = {L.job.proto, L.job.tag(6:end), L.job.N, L.job.topoSeed, L.S.delivered, L.S.HND, L.S.L80, L.S.FND}; %#ok<AGROW>
end
fid = fopen(fullfile(resultsDir, 'tuning_summary.csv'), 'w');
fprintf(fid, 'protocol,config,meanNormDelivered,meanDelivered_N100,meanDelivered_N200,meanHND_N100,meanL80_N100,meanFND_N100\n');
T = struct();
for pr = {'EER-DRL', 'EER-AC'}
    sel = strcmp(rows(:,1), pr{1});
    R = rows(sel,:);
    keys = unique(cellfun(@(n, s) sprintf('%d_%d', n, s), R(:,3), R(:,4), 'UniformOutput', false));
    score = zeros(numel(names), 1);
    for g = 1:numel(names)
        v = [];
        for kk = 1:numel(keys)
            m  = strcmp(cellfun(@(n, s) sprintf('%d_%d', n, s), R(:,3), R(:,4), 'UniformOutput', false), keys{kk});
            best = max(cell2mat(R(m,5)));
            mg = m & strcmp(R(:,2), names{g});
            v(end+1) = cell2mat(R(mg,5))/best; %#ok<AGROW>
        end
        score(g) = mean(v);
        m100 = strcmp(R(:,2), names{g}) & cell2mat(R(:,3)) == 100;
        m200 = strcmp(R(:,2), names{g}) & cell2mat(R(:,3)) == 200;
        fprintf(fid, '%s,%s,%.4f,%.1f,%.1f,%.1f,%.1f,%.1f\n', pr{1}, names{g}, score(g), ...
            mean(cell2mat(R(m100,5))), mean(cell2mat(R(m200,5))), mean(cell2mat(R(m100,6))), ...
            mean(cell2mat(R(m100,7))), mean(cell2mat(R(m100,8))));
    end
    [~, b] = max(score);
    fld = lower(strrep(pr{1}(5:end), '-', ''));      % 'drl' or 'ac'
    T.(fld) = grid{b};
    fprintf('%s: best %s (normalised delivered %.4f)\n', pr{1}, names{b}, score(b));
end
fclose(fid);
drl = T.drl;  ac = T.ac; %#ok<NASGU>
save(fullfile(resultsDir, 'tuned_params.mat'), 'drl', 'ac', '-v7');
end
