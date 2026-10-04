function J = jain_index(v)
%JAIN_INDEX  Jain's fairness index (sum v)^2 / (n * sum v.^2), in [1/n, 1].
v = v(:);
if isempty(v) || all(v == 0)
    J = NaN;
else
    J = sum(v)^2/(numel(v)*sum(v.^2));
end
end
