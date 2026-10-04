function P = apply_overrides(P, proto, ov)
%APPLY_OVERRIDES  Copy the fields of struct ov into the protocol block of P.
%   proto 'EER-AC' -> P.ac, 'EER-DRL' -> P.drl, 'EER-RL' -> P.rl.
if isempty(ov), return; end
switch upper(proto)
    case {'EER-AC', 'EER-H'}, blk = 'ac';
    case 'EER-DRL', blk = 'drl';
    case 'EER-RL',  blk = 'rl';
    otherwise, error('apply_overrides:proto', 'Unknown protocol %s', proto);
end
f = fieldnames(ov);
for i = 1:numel(f)
    P.(blk).(f{i}) = ov.(f{i});
end
end
