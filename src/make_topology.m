function topo = make_topology(N, seed, P)
%MAKE_TOPOLOGY  Random deployment used as the "dataset" of the study.
%   topo = MAKE_TOPOLOGY(N, seed, P) places N nodes uniformly at random in a
%   P.area x P.area field and draws their initial energy uniformly from
%   P.E0range. The same seed always gives the same deployment, so every
%   protocol is evaluated on identical topologies (paired design).
%
%   If data/topologies/N<N>_seed<seed>.csv exists (written by
%   EXPORT_TOPOLOGIES with full double precision), the deployment is read
%   from that file instead. MATLAB and GNU Octave seed their random number
%   generators differently, so the CSV files are the reference deployments
%   and guarantee that both environments simulate identical networks.

root = fileparts(fileparts(mfilename('fullpath')));
f = fullfile(root, 'data', 'topologies', sprintf('N%d_seed%d.csv', N, seed));
topo.N    = N;
topo.seed = seed;
if exist(f, 'file')
    A = dlmread(f, ',', 1, 0);
    topo.x  = A(:,2);
    topo.y  = A(:,3);
    topo.E0 = A(:,4);
    return;
end
rng(seed);
topo.x  = rand(N,1) * P.area;
topo.y  = rand(N,1) * P.area;
topo.E0 = P.E0range(1) + (P.E0range(2) - P.E0range(1)) * rand(N,1);
end
