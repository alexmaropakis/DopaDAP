function loadSessions_lever(sessionpath, options)
    % loadSessions_lever Preprocess and synchronize a lever-press ICSS session.
    %
    %   loadSessions_lever(sessionpath) loads the Plexon NIDAQ .mat recording(s)
    %   in sessionpath, binarizes the lever-paradigm channels, synchronizes NIDAQ
    %   with up to two Bonsai cameras, optionally trims to the behavioral window,
    %   and writes the four-file output contract used by the analysis pipeline.
    %
    %   NIDAQ is the single source of truth: it is both the reference clock and
    %   the behavior clock. All channel assignments are passed as options, so the
    %   processing helpers stay paradigm-agnostic; only this wrapper knows the
    %   lever wiring. A licking wrapper can reuse the same helpers with different
    %   channel options.
    %
    %   Channel options (defaults are the lever rig):
    %     channels       raw .mat field names to pull
    %     channelNames   output name per channel
    %     methods        binarization per channel: 'schmitt'|'midpoint'|'none'
    %     thresholds     N-by-2 [high low] per channel; NaN where not yet known.
    %                    Fill IR_Sensor / LED here once measured; a 'schmitt'
    %                    channel with NaN thresholds errors clearly.
    %     eventChannel   channel whose onsets drive cap/trim (default "Lever")
    %     syncChannel    cross-system sync channel (default "Sync_Pulse")
    %
    %   Camera options:
    %     cameras        "none"|"cam1"|"cam2"|"both" (default "both"),
    %                    intersected with what is actually found
    %     syncHeader     Bonsai sync column header (default "Item3")
    %     frameCounterHeader / timeHeader  optional Bonsai columns; supplying the
    %                    frame counter enables skipped-frame filling
    %     camFs          nominal frame rate if no time column (default NaN)
    %
    %   Session options:
    %     Fs             NIDAQ sampling rate (default 1000)
    %     trimFrames     trim to first/last event with padding (default true)
    %     maxTrials      event cap when trimming (default 400)
    %     padSeconds     padding around first/last event (default 10)
    %     reloadAll      redo even if sync_ output exists (default false)
    %     plotSync       save the sync diagnostic figure (default true)
    %     outputName / outputPath  override output naming/location

    arguments
        sessionpath (1,1) string

        options.channels (1,:) string = ["AI01","AI02","AI06","AI07","AI08"]
        options.channelNames (1,:) string = ["Laser","LED","IR_Sensor","Lever","Sync_Pulse"]
        options.methods (1,:) string = ["schmitt","none","midpoint","schmitt","midpoint"] % make sure to edit with real methods!
        options.thresholds double = [-200 -800; NaN NaN; NaN NaN; 3000 300; NaN NaN] % make sure to edit with real methods!
        options.eventChannel (1,1) string = "Lever"
        options.syncChannel (1,1) string = "Sync_Pulse"

        options.cameras (1,1) string = "both"
        options.syncHeader (1,1) string = "Item3"
        options.frameCounterHeader (1,1) string = "Item4"
        options.timeHeader (1,1) string = ""
        options.camFs (1,1) double = NaN

        options.Fs (1,1) double = 1000
        options.trimFrames (1,1) logical = true
        options.maxTrials (1,1) double = 400
        options.padSeconds (1,1) double = 10
        options.reloadAll (1,1) logical = false
        options.plotSync (1,1) logical = true
        options.outputName (1,1) string = ""
        options.outputPath (1,1) string = ""
    end

    if ~isfolder(sessionpath)
        error('loadSessions_lever:FolderNotFound', ...
            'Could not find session folder: %s', char(sessionpath));
    end

    % Session metadata
    dirsplit = strsplit(char(sessionpath), filesep);
    sessionName = dirsplit{end};
    session = struct();
    session.name = sessionName;
    session.path = char(sessionpath);
    disp(['********** ' sessionName ' **********']);

    if options.outputName == ""; options.outputName = string(sessionName); end
    if options.outputPath == ""; options.outputPath = sessionpath; end

    syncOut      = fullfile(char(options.outputPath), ['sync_' char(options.outputName) '.mat']);
    timeseriesOut= fullfile(char(options.outputPath), ['timeseries_' char(options.outputName) '.mat']);
    dataOut      = fullfile(char(options.outputPath), ['data_' char(options.outputName) '.mat']);
    behaviorOut  = fullfile(char(options.outputPath), ['behavior_' char(options.outputName) '.mat']);

    % Skip if already synced
    if ~options.reloadAll && isfile(syncOut)
        disp('Loading stop: sync file found. Set reloadAll=true to redo.');
        return;
    end
    if ~exist(char(options.outputPath), 'dir'); mkdir(char(options.outputPath)); end

    % Initialize the four output files up front, matching the pipeline contract
    save(behaviorOut, 'sessionName', 'session', '-v7.3');
    save(syncOut, 'sessionName', 'session', '-v7.3');
    save(timeseriesOut, 'sessionName', 'session', '-v7.3');
    save(dataOut, 'sessionName', 'session', '-v7.3');

    % Detect cameras and intersect with the request
    activeCams = detectCameras(sessionpath, options.cameras);

    % Step 1-2: concatenate and binarize NIDAQ
    raw = concatRawMat(sessionpath, options.channels, options.channelNames);
    bin = binarizeChannels(raw, options.channelNames, options.methods, options.thresholds);
    assert(ismember(options.syncChannel, bin.Properties.VariableNames), ...
        'Sync channel %s must be binarized (method must not be "none").', options.syncChannel);
    assert(ismember(options.eventChannel, bin.Properties.VariableNames), ...
        'Event channel %s must be binarized (method must not be "none").', options.eventChannel);

    ni = struct();
    ni.raw = raw;
    ni.bin = bin;
    ni.Fs = options.Fs;
    ni.eventName = char(options.eventChannel);
    ni.syncName = char(options.syncChannel);

    % Step 2b: read each active camera
    cameras = struct('name', {}, 'csvPath', {}, 'videoPath', {}, 'data', {}, 't', {});
    for i = 1:numel(activeCams)
        try
            d = readCameraSync(activeCams(i).csvPath, ...
                'syncHeader', options.syncHeader, ...
                'frameCounterHeader', options.frameCounterHeader, ...
                'timeHeader', options.timeHeader, ...
                'camFs', options.camFs);
            if isnan(d.camFs)
                error('Camera %s has no frame rate (no time column and no camFs).', ...
                    activeCams(i).name);
            end
            cameras(end+1) = struct('name', activeCams(i).name, ...
                'csvPath', activeCams(i).csvPath, ...
                'videoPath', activeCams(i).videoPath, ...
                'data', d, 't', []); %#ok<AGROW>
        catch ME
            warning('loadSessions_lever:CameraSkipped', ...
                'Skipping %s: %s', activeCams(i).name, ME.message);
        end
    end

    % Step 3: synchronize cameras to NIDAQ
    if ~isempty(cameras)
        camForSync = struct('name', {}, 'bin', {}, 'Fs', {});
        for c = 1:numel(cameras)
            camForSync(c) = struct('name', cameras(c).name, ...
                'bin', cameras(c).data.bin, 'Fs', cameras(c).data.camFs);
        end
        sync = syncSystems(bin.(ni.syncName), ni.Fs, camForSync, ...
            'plot', options.plotSync, 'outputPath', options.outputPath);
        ni.t = sync.timeNI(:);
        for c = 1:numel(cameras)
            cameras(c).t = sync.timeCamera.(char(cameras(c).name))(:);
        end
    else
        % No cameras: NIDAQ-only common time, t=0 at recording start
        sync = struct();
        sync.timeNI = (0:height(bin)-1) / ni.Fs;
        sync.behaviorOffset.NI = 0;
        ni.t = sync.timeNI(:);
    end

    % Step 4: trim in common time (toggleable)
    [ni, cameras, window] = trimToEvent(ni, cameras, sync, ...
        'trimFrames', options.trimFrames, ...
        'maxTrials', options.maxTrials, ...
        'padSeconds', options.padSeconds);

    % Assemble params.sync with pipeline field names
    params = struct();
    params.sync.behaviorFs = ni.Fs;
    params.sync.timeNI = ni.t(:)';
    params.sync.behaviorOffset.NI = 0;
    params.sync.trimWindow = window;
    params.sync.trimmed = options.trimFrames;
    if isfield(sync, 'commonStartNI'); params.sync.commonStartNI = sync.commonStartNI; end
    for c = 1:numel(cameras)
        nm = char(cameras(c).name);
        params.sync.camFs.(nm) = cameras(c).data.camFs;
        params.sync.timeCamera.(nm) = cameras(c).t(:)';
        params.sync.commonStartCamera.(nm) = sync.commonStartCamera.(nm);
        params.sync.behaviorOffset.Camera.(nm) = sync.behaviorOffset.Camera.(nm);
        % Frame window into the untrimmed .avi for the behavioral window. Given
        % 1:1 CSV-to-video frames, this selects the matching video frames at
        % analysis time, so the video itself is never cut.
        params.sync.frameWindow.(nm) = cameras(c).frameWindow;
    end

    % Build the DataJoint-compatible timeSeries array (no resampling)
    timeSeries = buildTimeSeries(ni, cameras);

    % Record systems involved
    session.withNI = true;
    session.withCamera = ~isempty(cameras);
    session.cameraNames = string({cameras.name});
    params.session = session;

    % Save outputs. raw/bin and named event channels go to data_; sync to sync_;
    % timeSeries to timeseries_; session metadata already in behavior_.
    raw = ni.raw; bin = ni.bin; t = ni.t; Fs = ni.Fs; 
    save(dataOut, 'raw', 'bin', 't', 'Fs', '-append');
    for c = 1:numel(cameras)
        camVar = cameras(c).data;
        camName = ['camera_' char(cameras(c).name)];
        eval([camName ' = camVar;']);
        save(dataOut, camName, '-append');
    end

    save(syncOut, 'params', 'session', '-append');
    save(timeseriesOut, 'timeSeries', '-append');

    % Also write the conventional per-session processed file
    processedOut = fullfile(char(options.outputPath), [char(options.outputName) '_processed.mat']);
    save(processedOut, 'raw', 'bin', 'Fs', 't');
    fprintf('Saved outputs for %s (%d NIDAQ samples)\n', sessionName, height(bin));
end

function activeCams = detectCameras(sessionpath, request)
    % detectCameras Find cam1/cam2 csv+avi pairs and intersect with the request.
    %   request is "none"|"cam1"|"cam2"|"both". A requested-but-missing camera is
    %   warned about; a present-but-not-requested camera is ignored.
    activeCams = struct('name', {}, 'csvPath', {}, 'videoPath', {});

    request = lower(request);
    if request == "none"; return; end
    if request == "both"
        wanted = ["cam1", "cam2"];
    else
        wanted = request;
    end

    for w = 1:numel(wanted)
        tag = char(wanted(w));
        csvHits = dir(fullfile(char(sessionpath), '**', ['times_' tag '*.csv']));
        if isempty(csvHits)
            warning('detectCameras:NotFound', ...
                'Requested %s but no times_%s*.csv found.', tag, tag);
            continue;
        end
        aviHits = dir(fullfile(csvHits(1).folder, [tag '_*.avi']));
        if isempty(aviHits)
            videoPath = '';
        else
            videoPath = fullfile(aviHits(1).folder, aviHits(1).name);
        end
        activeCams(end+1) = struct('name', string(tag), ...
            'csvPath', fullfile(csvHits(1).folder, csvHits(1).name), ...
            'videoPath', videoPath); %#ok<AGROW>
    end
end

function timeSeries = buildTimeSeries(ni, cameras)
    % buildTimeSeries DataJoint-compatible per-signal struct array. No resampling:
    % each signal keeps its native rate, bridged by the common timestamp.
    timeSeries = struct('name', {}, 'system', {}, 'finalFs', {}, ...
        'demux_freq', {}, 'behavior_offset', {}, 'commonTime', {}, 'data', {});

    binNames = setdiff(ni.bin.Properties.VariableNames, {'Time'});
    for c = 1:numel(binNames)
        nm = binNames{c};
        timeSeries(end+1) = struct('name', nm, 'system', 'NI', ...
            'finalFs', ni.Fs, 'demux_freq', [], 'behavior_offset', 0, ...
            'commonTime', ni.t(:)', 'data', ni.bin.(nm)(:)'); %#ok<AGROW>
    end
    for c = 1:numel(cameras)
        nm = char(cameras(c).name);
        timeSeries(end+1) = struct('name', [nm '_sync'], 'system', 'Cam', ...
            'finalFs', cameras(c).data.camFs, 'demux_freq', [], ...
            'behavior_offset', cameras(c).t(1), ...
            'commonTime', cameras(c).t(:)', ...
            'data', cameras(c).data.bin(:)');
    end
end
