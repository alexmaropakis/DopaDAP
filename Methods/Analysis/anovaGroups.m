function result = anovaGroups(groups, options)
% anovaGroups  One-way ANOVA across several samples: the omnibus "do these
% differ at all?" behind a bar panel.
%
% logTransform is for intervals. ANOVA wants roughly normal, equal-variance
% groups, and raw intervals are right-skewed over decades; logging fixes both,
% and on logs the test is about the RATIOS between groups, which is the
% scale-free question about an interval anyway. Rates, counts and ratios are
% left alone.
%
% NOTE it treats every group as independent. Where two groups are the same
% subjects measured twice -- before and after the stim -- the one-way ANOVA
% throws that pairing away. It answers whether the groups differ at all; a
% paired test beside it is what respects the design and says where.
%
% Needs the Statistics Toolbox for anova1.
%
% INPUT
%   groups - cell array, one vector of values per group
%
% OPTIONS
%   logTransform - test log10 of the values instead of the values
%   name         - what the values are, for the label
%
% OUTPUT
%   result - .p .F .df .n .label, and .used, the groups that had enough data

arguments
    groups cell
    options.logTransform logical = false
    options.name (1,:) char = ''
end

values = [];
index  = [];
used   = [];
for g = 1:numel(groups)
    sample = groups{g}(:);
    sample = sample(~isnan(sample));
    if options.logTransform
        sample = log10(sample(sample > 0));
    end
    if numel(sample) < 2
        continue
    end
    values = [values; sample];                      %#ok<AGROW>
    index  = [index;  repmat(g, numel(sample), 1)]; %#ok<AGROW>
    used(end+1) = g;                                %#ok<AGROW>
end

result = struct('p', NaN, 'F', NaN, 'df', [NaN NaN], 'n', numel(values), ...
    'used', used, 'label', 'too few groups to test');
if numel(used) < 2
    return
end

[result.p, table] = anova1(values, index, 'off');
result.F  = table{2,5};
result.df = [table{2,3}, table{3,3}];

name = strtrim(options.name);
if options.logTransform
    name = strtrim(['log_{10} ' name]);
end
if ~isempty(name)
    name = [' on ' name];
end
result.label = sprintf('ANOVA%s: F(%d,%d) = %.2f, p = %s', name, ...
    result.df(1), result.df(2), result.F, formatPValue(result.p));

end
