function [grid, names] = tuning_grid()
%TUNING_GRID  Identical grid for the two parameters neither EER-DRL nor
%   EER-AC fixes a priori: the CH hand-over threshold (rotFrac; 0 means a
%   new election every round) and the CH cap (chRatio; Inf means no cap,
%   0.1 is the 10% ratio of EER-DRL's Table II).
rot = [0 0.05 0.1 0.2 0.4 0.6];
cap = [0.1 Inf];
grid = {};  names = {};
for c = cap
    for r = rot
        grid{end+1} = struct('rotFrac', r, 'chRatio', c); %#ok<AGROW>
        if isinf(c), cs = 'none'; else, cs = sprintf('%g', c); end
        names{end+1} = sprintf('rot%g-cap%s', r, cs); %#ok<AGROW>
    end
end
end
