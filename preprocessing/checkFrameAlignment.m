function info = checkFrameAlignment(csvPath, aviPath, options)
    % checkFrameAlignment Sanity-check a Bonsai camera CSV against its video.
    %
    %   info = checkFrameAlignment(csvPath, aviPath) reports whether the frame
    %   counter column looks like a monotonic index (not a timestamp), how many
    %   frames the CSV and video each contain, and how many skipped frames the
    %   counter implies. Run this on one session before trusting skipped-frame
    %   filling across a batch.
    %
    %   Options:
    %     frameCounterHeader  header of the frame-counter column (default "Item4")
    %     syncHeader          header of the sync column (default "Item3")

    arguments
        csvPath (1,1) string
        aviPath (1,1) string = ""
        options.frameCounterHeader (1,1) string = "Item4"
        options.syncHeader (1,1) string = "Item3"
    end

    T = readtable(csvPath, 'VariableNamingRule', 'preserve');
    vars = string(T.Properties.VariableNames);
    assert(any(vars == options.frameCounterHeader), ...
        'Column "%s" not found. Columns: %s', ...
        options.frameCounterHeader, strjoin(vars, ', '));

    fc = double(T.(char(options.frameCounterHeader)));
    d = diff(fc);

    info = struct();
    info.nRowsCSV = height(T);
    info.firstValue = fc(1);
    info.lastValue = fc(end);
    info.isMonotonic = all(d >= 0);
    info.allStepsOne = all(d == 1);
    info.medianStep = median(d);
    info.looksLikeCounter = info.isMonotonic && info.medianStep == 1 && ...
        all(fc == round(fc));
    info.nSkipped = sum(d > 1);
    info.nFramesImplied = info.lastValue - info.firstValue + 1;

    % Compare against the video if provided
    if aviPath ~= "" && isfile(aviPath)
        try
            v = VideoReader(char(aviPath));
            info.nFramesVideo = floor(v.Duration * v.FrameRate);
            info.csvVideoMismatch = info.nRowsCSV - info.nFramesVideo;
        catch ME
            info.nFramesVideo = NaN;
            info.csvVideoMismatch = NaN;
            info.videoError = ME.message;
        end
    else
        info.nFramesVideo = NaN;
        info.csvVideoMismatch = NaN;
    end

    % Report
    fprintf('Frame-counter column "%s":\n', options.frameCounterHeader);
    if info.looksLikeCounter
        fprintf('  Looks like a frame counter (monotonic integer, median step 1).\n');
    else
        fprintf(['  WARNING: does NOT look like a frame counter ' ...
            '(median step %.3g, monotonic=%d). It may be a timestamp; if so use ' ...
            'it as timeHeader, not frameCounterHeader.\n'], ...
            info.medianStep, info.isMonotonic);
    end
    fprintf('  CSV rows: %d   counter span: %d   implied skips: %d\n', ...
        info.nRowsCSV, info.nFramesImplied, info.nSkipped);
    if ~isnan(info.nFramesVideo)
        fprintf('  Video frames: %d   CSV-video mismatch: %d\n', ...
            info.nFramesVideo, info.csvVideoMismatch);
        if info.csvVideoMismatch ~= 0
            fprintf(['  NOTE: CSV and video frame counts differ. Filling the CSV ' ...
                'alone will not keep row N aligned to video frame N for pose work.\n']);
        end
    end
end
