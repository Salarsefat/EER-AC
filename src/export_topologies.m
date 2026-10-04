function export_topologies(outDir)
%EXPORT_TOPOLOGIES  Write every deployment used in the study as CSV.
%   Files: <outDir>/N<N>_seed<s>.csv with columns id, x_m, y_m, E0_J.
%   Test deployments: seeds 101-110 for N = 50, 100, 200, 500.
%   Validation (tuning) deployments: seeds 1-5 (N = 100), 1-3 (N = 200).
if nargin < 1, outDir = fullfile('data', 'topologies'); end
if ~exist(outDir, 'dir'), mkdir(outDir); end
P = default_params();
sets = {50, 101:110; 100, [1:5, 101:110]; 200, [1:3, 101:110]; 500, 101:110};
for i = 1:size(sets,1)
    N = sets{i,1};
    for s = sets{i,2}
        topo = make_topology(N, s, P);
        fid = fopen(fullfile(outDir, sprintf('N%d_seed%d.csv', N, s)), 'w');
        fprintf(fid, 'id,x_m,y_m,E0_J\n');
        for n = 1:N
            fprintf(fid, '%d,%.17g,%.17g,%.17g\n', n, topo.x(n), topo.y(n), topo.E0(n));
        end
        fclose(fid);
    end
end
end
