function sync = syncSystems(niSync, niFs, cameras, options)
    % syncSystems Place NIDAQ and up to two cameras on a common timeline.
    %
    %   sync = syncSystems(niSync, niFs, cameras) uses the shared sync pulse to
    %   assign every NIDAQ sample and every camera frame a common timestamp, with
    %   NIDAQ as the baseline clock. The method follows the Sabatini pipeline:
    %   compute each system's inter-pulse intervals, z-score them, cross-correlate
    %   each camera's ISI sequence against NIDAQ's to recover the lag and first
    %   common pulse, then fill timestamps with assignTimeStamp.
    %
    %   Inputs:
    %     niSync    binary NIDAQ sync vector (0/1)
    %     niFs      NIDAQ sampling rate
    %     cameras   struct array, each with fields:
    %                 name  camera tag, e.g. "cam1"
    %                 bin   binary per-frame sync vector
    %                 Fs    camera frame rate
    %
    %   Options:
    %     plot            show the sync diagnostic figure (default false)
    %     outputPath      where to save the diagnostic png (default "")
    %
    %   Returned struct:
    %     timeNI                  common time per NIDAQ sample (t=0 at common start)
    %     timeCamera.(name)       common time per frame for each camera
    %     commonStartNI           NIDAQ sample index of the common start pulse
    %     commonStartCamera.(name)
    %     behaviorOffset.Camera.(name)   timeCamera(1) - timeNI(1)
    %     idx_NI, idx_Cam.(name)  matched rising-edge indices (for diagnostics)

    arguments
        niSync (:,1) double
        niFs (1,1) double
        cameras struct
        options.plot (1,1) logical = false
        options.outputPath (1,1) string = ""
    end

    niSync = niSync(:) > 0;
    syncNI_diff = [false; diff(niSync) == 1];
    ni_idx = find(syncNI_diff);
    assert(numel(ni_idx) > 2, 'Too few NIDAQ sync pulses to synchronize.');
    ISI_ni = diff(ni_idx) / niFs;

    % Per camera: xcorr its ISI against NIDAQ to find the lag and first pulse.
    % Cam_inBaseline is the NIDAQ sample at the camera's first usable pulse.
    nCam = numel(cameras);
    camInfo = struct('name', {}, 'cam_idx', {}, 'firstInCamIdx', {}, ...
        'inBaselineIdx', {}, 'inBaseline', {}, 'Fs', {}, 'bin', {});

    for c = 1:nCam
        camBin = cameras(c).bin(:) > 0;
        syncCam_diff = [false; diff(camBin) == 1];
        cam_idx = find(syncCam_diff);
        assert(numel(cam_idx) > 2, ...
            'Too few sync pulses in %s to synchronize.', cameras(c).name);
        ISI_cam = diff(cam_idx) / cameras(c).Fs;

        [r, lags] = xcorr(zscore(ISI_ni), zscore(ISI_cam), 'none');
        [~, mi] = max(r);
        lag = lags(mi);

        if lag >= 0
            firstInCamIdx = 1;
            inBaselineIdx = 1 + lag;
        else
            firstInCamIdx = 1 - lag;
            inBaselineIdx = 1;
        end
        inBaselineIdx = max(inBaselineIdx, 1);
        firstInCamIdx = max(firstInCamIdx, 1);

        camInfo(c).name = cameras(c).name;
        camInfo(c).cam_idx = cam_idx;
        camInfo(c).firstInCamIdx = firstInCamIdx;
        camInfo(c).inBaselineIdx = inBaselineIdx;
        camInfo(c).inBaseline = ni_idx(min(inBaselineIdx, numel(ni_idx)));
        camInfo(c).Fs = cameras(c).Fs;
        camInfo(c).bin = camBin;
    end

    % Find the common start across NIDAQ and all cameras. The latest onset wins,
    % since a system that comes online later defines when all are recording.
    firstPulse_inNI = ni_idx(1);
    firstSamp = firstPulse_inNI;
    for c = 1:nCam
        firstSamp = [firstSamp, camInfo(c).inBaseline]; %#ok<AGROW>
    end
    [commonStartNI, winner] = max(firstSamp);

    % If a camera (not NIDAQ) defines the common start, shift each camera's first
    % pulse forward by the index difference, matching the reference logic.
    if winner == 1
        commonStartIdxNI = find(ni_idx == firstPulse_inNI, 1);
    else
        commonStartIdxNI = camInfo(winner-1).inBaselineIdx;
    end

    % Build the NIDAQ common-time vector
    timeNI = zeros(1, numel(niSync));
    for i = 1:numel(niSync)
        timeNI(i) = (i - commonStartNI) / niFs;
    end
    idx_NI = find(syncNI_diff(commonStartNI:end)) + commonStartNI - 1;
    t0 = timeNI(commonStartNI);

    sync = struct();
    sync.timeCamera = struct();
    sync.commonStartCamera = struct();
    sync.behaviorOffset = struct();
    sync.behaviorOffset.Camera = struct();
    sync.idx_Cam = struct();

    for c = 1:nCam
        nm = char(camInfo(c).name);

        % Shift this camera's first pulse if another system started later
        if winner == 1
            firstPulse_inCam = camInfo(c).cam_idx(camInfo(c).firstInCamIdx);
        else
            diffIdx = commonStartIdxNI - camInfo(c).inBaselineIdx;
            shiftedIdx = camInfo(c).firstInCamIdx + diffIdx;
            shiftedIdx = max(shiftedIdx, 1);
            firstPulse_inCam = camInfo(c).cam_idx(min(shiftedIdx, numel(camInfo(c).cam_idx)));
        end

        camBin = camInfo(c).bin;
        syncCam_diff = [false; diff(camBin) == 1];
        timeCamera = zeros(1, numel(camBin));
        idx_Cam = find(syncCam_diff(firstPulse_inCam:end)) + firstPulse_inCam - 1;

        [timeCamera, ~] = assignTimeStamp(timeCamera, timeNI, idx_Cam, idx_NI, camInfo(c).Fs);
        timeCamera = timeCamera - t0;

        sync.timeCamera.(nm) = timeCamera;
        sync.commonStartCamera.(nm) = firstPulse_inCam;
        sync.behaviorOffset.Camera.(nm) = timeCamera(1) - (timeNI(1) - t0);
        sync.idx_Cam.(nm) = idx_Cam;
    end

    timeNI = timeNI - t0;

    sync.timeNI = timeNI;
    sync.commonStartNI = commonStartNI;
    sync.idx_NI = idx_NI;
    sync.niFs = niFs;
    sync.behaviorOffset.NI = 0;

    if options.plot
        plotSyncDiagnostics(sync, cameras, options.outputPath);
    end
end

function plotSyncDiagnostics(sync, cameras, outputPath)
    % plotSyncDiagnostics Plot common-time vectors and their derivatives, plus
    % the residual alignment error at each matched pulse.
    figure('Color', 'w');
    nCam = numel(cameras);
    tiledlayout(2 + nCam, 2);

    nexttile; plot(sync.timeNI); title('NI time (s)');
    nexttile; plot(diff(sync.timeNI)); title('d(timeNI)');

    for c = 1:nCam
        nm = char(cameras(c).name);
        tc = sync.timeCamera.(nm);
        nexttile; plot(tc); title([nm ' time (s)']);
        nexttile; plot(diff(tc)); title(['d(' nm ')']);
    end

    for c = 1:nCam
        nm = char(cameras(c).name);
        idxCam = sync.idx_Cam.(nm);
        l = min(numel(sync.idx_NI), numel(idxCam));
        nexttile([1 2]);
        plot(sync.timeNI(sync.idx_NI(1:l)) - sync.timeCamera.(nm)(idxCam(1:l)));
        title(['NI - ' nm ' residual at pulses (s)']);
    end

    if outputPath ~= ""
        saveas(gcf, fullfile(char(outputPath), 'Summary_syncing_timestamp.png'));
    end
end
