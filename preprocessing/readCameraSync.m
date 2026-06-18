function cam = readCameraSync(csvPath, options)
    % readCameraSync Read a Bonsai camera CSV and extract its sync trace.
    %
    %   cam = readCameraSync(csvPath) reads the CSV at csvPath, binarizes the
    %   per-frame sync line, and returns a struct used downstream for aligning
    %   the camera to NIDAQ. The sync column is read by header name so column
    %   position cannot break it.
    %
    %   Options:
    %     syncHeader          header of the sync column (default "Item3")
    %     frameCounterHeader  header of the frame-counter column, if present.
    %                         Required to detect and fill skipped frames; if
    %                         empty, filling is skipped and a row index is used.
    %     timeHeader          header of a per-frame time/timestamp column, if
    %                         present. If given, frame rate is computed from it;
    %                         otherwise camFs must be supplied or is left empty.
    %     camFs               nominal frame rate, used only when no time column
    %                         is available (default NaN)
    %     sensitivity         midpoint threshold position between low and high
    %                         percentile, 0..1 (default 0.5)
    %
    %   Returned struct fields:
    %     bin         per-frame binary sync (column vector)
    %     risingEdge  indices of sync rising edges
    %     frameID     frame counter (or row index if none)
    %     frameTime   per-frame time in camera seconds (empty if unavailable)
    %     camFs       frame rate (computed, supplied, or NaN)
    %     skipped     indices where a frame gap was detected
    %     table       the (optionally skipped-frame-filled) raw table

    arguments
        csvPath (1,1) string
        options.syncHeader (1,1) string = "Item3"
        options.frameCounterHeader (1,1) string = ""
        options.timeHeader (1,1) string = ""
        options.camFs (1,1) double = NaN
        options.sensitivity (1,1) double = 0.5
    end

    if ~isfile(csvPath)
        error('readCameraSync:FileNotFound', ...
            'Could not find CSV file: %s', char(csvPath));
    end

    T = readtable(csvPath, 'VariableNamingRule', 'preserve');
    vars = string(T.Properties.VariableNames);

    assert(any(vars == options.syncHeader), ...
        'Sync column "%s" not found. Available columns: %s', ...
        options.syncHeader, strjoin(vars, ', '));

    % Frame counter, used for skipped-frame detection when available
    hasFrameCounter = options.frameCounterHeader ~= "" && ...
        any(vars == options.frameCounterHeader);
    if hasFrameCounter
        frameID = double(T.(char(options.frameCounterHeader)));
    else
        frameID = (1:height(T))';
    end

    % Detect and fill skipped frames by repeating the previous row, so the time
    % base stays continuous. Only possible with a real frame counter.
    skipped = find(diff(frameID) > 1);
    if hasFrameCounter && ~isempty(skipped) && numel(skipped) <= 1000
        disp(['readCameraSync: filling ' num2str(numel(skipped)) ' skipped frames']);
        fillIn = T([], :);
        for i = 1:numel(skipped)
            prevFrame = frameID(skipped(i));
            postFrame = frameID(skipped(i)+1);
            gap = postFrame - prevFrame;
            block = repmat(T(skipped(i), :), gap-1, 1);
            block.(char(options.frameCounterHeader)) = (prevFrame+1 : postFrame-1)';
            fillIn = [fillIn; block]; %#ok<AGROW>
        end
        T = sortrows([T; fillIn], char(options.frameCounterHeader));
        frameID = double(T.(char(options.frameCounterHeader)));
        skipped = find(diff(frameID) > 1);
        if ~isempty(skipped)
            disp(['readCameraSync: ' num2str(numel(skipped)) ...
                ' skipped frames remain after filling']);
        end
    elseif ~isempty(skipped)
        disp(['readCameraSync: ' num2str(numel(skipped)) ...
            ' skipped frames detected (no frame-counter fill applied)']);
    end

    % Per-frame time and frame rate
    frameTime = [];
    camFs = options.camFs;
    if options.timeHeader ~= "" && any(vars == options.timeHeader)
        tcol = T.(char(options.timeHeader));
        if isduration(tcol)
            frameTime = seconds(tcol);
        elseif isdatetime(tcol)
            frameTime = seconds(tcol - tcol(1));
        else
            frameTime = double(tcol);
        end
        frameTime = frameTime - frameTime(1);
        camFs = 1 / median(diff(frameTime));
    end

    % Binarize the sync line scale-independently
    sync = double(T.(char(options.syncHeader)));
    spread = prctile(sync, 95) - prctile(sync, 5);
    threshold = prctile(sync, 5) + spread * options.sensitivity;
    bin = double(sync > threshold);

    cam = struct();
    cam.bin = bin(:);
    cam.risingEdge = find(diff([0; bin(:)]) == 1);
    cam.frameID = frameID(:);
    cam.frameTime = frameTime;
    cam.camFs = camFs;
    cam.skipped = skipped;
    cam.table = T;
end
