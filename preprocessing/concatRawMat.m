function raw = concatRawMat(sessionpath, channels, channelNames)
    % concatRawMat Concatenate raw Plexon .mat files in a session folder.
    %
    %   raw = concatRawMat(sessionpath, channels, channelNames) finds every raw
    %   .mat file in sessionpath, pulls the requested analog channels from each,
    %   concatenates them end to end across files in name order, and returns a
    %   table whose variables are named by channelNames.
    %
    %   Inputs:
    %     sessionpath   folder containing the raw .mat recordings
    %     channels      string array of raw field names to pull, e.g.
    %                   ["AI01","AI02","AI06","AI07","AI08"]
    %     channelNames  string array of output names, same length as channels,
    %                   e.g. ["Laser","LED","IR_Sensor","Lever","Sync_Pulse"]
    %
    %   Files whose names contain _processed or start with sync_ are treated as
    %   our own outputs and skipped. A file that fails to load is skipped with a
    %   warning rather than halting the whole concatenation.

    arguments
        sessionpath (1,1) string
        channels (1,:) string
        channelNames (1,:) string
    end

    assert(numel(channels) == numel(channelNames), ...
        'channels and channelNames must have the same length.');

    matFiles = dir(fullfile(char(sessionpath), '*.mat'));
    isOutput = contains({matFiles.name}, '_processed') | ...
        startsWith({matFiles.name}, 'sync_') | ...
        startsWith({matFiles.name}, 'data_') | ...
        startsWith({matFiles.name}, 'timeseries_') | ...
        startsWith({matFiles.name}, 'behavior_');
    matFiles = matFiles(~isOutput);
    assert(~isempty(matFiles), 'No raw .mat files found in %s', char(sessionpath));

    % Sort by name so concatenation follows recording order, which Plexon
    % exports encode in the filename.
    [~, order] = sort({matFiles.name});
    matFiles = matFiles(order);

    % Accumulate each channel across files
    cols = cell(1, numel(channels));
    for c = 1:numel(channels)
        cols{c} = [];
    end

    for k = 1:numel(matFiles)
        f = fullfile(matFiles(k).folder, matFiles(k).name);
        try
            s = load(f);
            for c = 1:numel(channels)
                field = char(channels(c));
                assert(isfield(s, field), 'Field %s not found in %s', field, f);
                cols{c} = [cols{c}; s.(field)(:)];
            end
        catch ME
            warning('concatRawMat:SkippedFile', ...
                'Skipping %s: %s', matFiles(k).name, ME.message);
        end
    end

    assert(~isempty(cols{1}), 'No data concatenated; all files failed to load.');

    raw = table(cols{:}, 'VariableNames', cellstr(channelNames));
end
