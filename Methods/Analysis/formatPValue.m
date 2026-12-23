function [text, stars] = formatPValue(p)
% formatPValue  A p-value as text, and its significance stars.
%
% Very small p-values go to one significant figure in exponent form rather
% than printing as "0.000", which reads as if the test returned zero.

arguments
    p double
end

if isnan(p)
    text = 'n/a';
    stars = '';
    return
end

if p < 0.001
    text = sprintf('%.0e', p);
    stars = '***';
elseif p < 0.01
    text = sprintf('%.3f', p);
    stars = '**';
elseif p < 0.05
    text = sprintf('%.3f', p);
    stars = '*';
else
    text = sprintf('%.3f', p);
    stars = 'n.s.';
end

end
