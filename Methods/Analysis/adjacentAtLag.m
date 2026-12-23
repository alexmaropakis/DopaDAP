function pairStart = adjacentAtLag(adjacent, lag)
% adjacentAtLag  Which values are genuinely `lag` events ahead of their
% partner, given which are genuinely one event ahead of theirs.
%
% Value i and value i+lag are lag apart only if every step in between was:
% adjacent(i) AND adjacent(i+1) AND ... AND adjacent(i+lag-1). Without this,
% a lag sweep over a series with the gaps removed invents longer and longer
% transitions the animal never performed.

arguments
    adjacent logical
    lag double = 1
end

adjacent = adjacent(:);
pairStart = adjacent;
for step = 1:lag-1
    pairStart = pairStart & [adjacent(step+1:end); false(step, 1)];
end
pairStart(max(end-lag+1, 1):end) = false;

end
