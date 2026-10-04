function [p, Wplus, n] = signrank_exact(a, b)
%SIGNRANK_EXACT  Two-sided exact Wilcoxon signed-rank test for paired data.
%   [p, Wplus, n] = SIGNRANK_EXACT(a, b) tests whether the paired
%   differences a - b are symmetric about zero. Zero differences are
%   dropped, tied absolute differences receive average ranks, and the exact
%   null distribution of W+ is obtained by dynamic programming over the
%   (possibly tied) ranks. No toolbox is needed.

d = a(:) - b(:);
d = d(~isnan(d) & d ~= 0);
n = numel(d);
if n == 0
    p = 1;  Wplus = 0;  return;
end
r  = tied_ranks(abs(d));
r2 = round(2*r);                 % average ranks are multiples of 1/2
Wplus2 = sum(r2(d > 0));
Wplus  = Wplus2/2;
total = sum(r2);
dist = zeros(1, total + 1);      % dist(s+1) = #sign patterns with sum s
dist(1) = 1;
for i = 1:n
    shifted = [zeros(1, r2(i)), dist(1:end - r2(i))];
    dist = dist + shifted;
end
dist = dist/2^n;
cdf  = cumsum(dist);
cdf0  = [0, cdf];
pLow  = cdf(Wplus2 + 1);                         % P(W+ <= w)
pHigh = 1 - cdf0(Wplus2 + 1);                    % P(W+ >= w)
p = min(1, 2*min(pLow, pHigh));
end

function r = tied_ranks(x)
[xs, o] = sort(x(:));
n = numel(xs);
r = zeros(n,1);
i = 1;
while i <= n
    j = i;
    while j < n && xs(j+1) == xs(i)
        j = j + 1;
    end
    r(o(i:j)) = (i + j)/2;
    i = j + 1;
end
end
