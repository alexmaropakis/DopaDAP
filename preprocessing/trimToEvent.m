function [ni, cameras, window] = trimToEvent(ni, cameras, sync, options)
    % trimToEvent Trim NIDAQ and cameras to the behavioral window, in common time.
    %
    %   [ni, cameras, window] = trimToEvent(ni, cameras, sync) caps the session at
    %   a maximum number of events and crops every system to the window spanning
    %   the first and last event with padding. Trimming happens AFTER sync, in the
    %   common timeline, so all systems are cropped by the same time window and
    %   stay registered.
    %
    %   The event channel (e.g. Lever) is read from ni.bin; its onsets define the
    %   window. Each camera is cropped by its own common-time vector falling
    %   inside that window, so a dropped frame just means a missing row rather
    %   than a cumulative offset.
    %
    %   Inputs:
    %     ni        struct with fields raw (table), bin (table), eventName, Fs,
    %               and t (timeNI from sync)
    %     cameras   struct array, each with fields name, data (readCameraSync
    %               output), and t (timeCamera from sync)
    %     sync      sync struct from syncSystems
    %
    %   Options:
    %     trimFrames  master toggle (default true). When false, nothing is cropped
    %                 and the full session is returned with window = [t(1) t(end)].
    %     maxTrials   cap on number of events when trimming (default 400)
    %     padSeconds  padding before first / after last event (default 10)
    %
    %   Outputs:
    %     ni, cameras  trimmed structs (time vectors re-zeroed to window start)
    %     window       [tStart tEnd] in common time used for the crop

    arguments
        ni struct
        cameras struct
        sync struct
        options.trimFrames (1,1) logical = true
        options.maxTrials (1,1) double = 400
        options.padSeconds (1,1) double = 10
    end

    eventBin = ni.bin.(ni.eventName);
    event_on = find(diff([0; eventBin(:)]) == 1);
    assert(~isempty(event_on), 'No events detected on channel %s.', ni.eventName);

    if ~options.trimFrames
        window = [ni.t(1), ni.t(end)];
        % No crop, but still record the full frame window so downstream code can
        % rely on the field existing regardless of the trim toggle.
        for c = 1:numel(cameras)
            fid = cameras(c).data.frameID;
            cameras(c).keepFrames = (1:numel(fid))';
            if ~isempty(fid)
                cameras(c).frameWindow = [fid(1), fid(end)];
            else
                cameras(c).frameWindow = [NaN, NaN];
            end
        end
        return;
    end

    % Cap the number of events, then take first and last of the capped set
    if numel(event_on) > options.maxTrials
        event_on = event_on(1:options.maxTrials);
    end
    first_evt = event_on(1);
    last_evt = event_on(end);

    tStart = ni.t(first_evt) - options.padSeconds;
    tEnd = ni.t(last_evt) + options.padSeconds;
    window = [tStart, tEnd];

    % Crop NIDAQ by sample time
    keepNI = ni.t >= tStart & ni.t <= tEnd;
    ni.raw = ni.raw(keepNI, :);
    ni.bin = ni.bin(keepNI, :);
    ni.t = ni.t(keepNI);
    ni.t = ni.t - ni.t(1);
    if ismember('Time', ni.bin.Properties.VariableNames)
        ni.bin.Time = ni.t(:);
    end

    % Crop each camera by frame time, keeping table and trace in register
    for c = 1:numel(cameras)
        tc = cameras(c).t;
        keepCam = tc >= tStart & tc <= tEnd;
        cameras(c).data.bin = cameras(c).data.bin(keepCam);
        keptFrameIDs = cameras(c).data.frameID(keepCam);
        cameras(c).data.frameID = keptFrameIDs;
        if ~isempty(cameras(c).data.frameTime)
            cameras(c).data.frameTime = cameras(c).data.frameTime(keepCam);
        end
        cameras(c).data.table = cameras(c).data.table(keepCam, :);
        cameras(c).t = tc(keepCam) - tStart;
        cameras(c).keepFrames = find(keepCam);

        % Record the true video-frame window from the frame counter, not the
        % table row indices. With skipped-frame filling, table rows include
        % synthetic entries that do not exist in the .avi; the frame counter is
        % the real video frame number. Given 1:1 CSV-to-video correspondence,
        % this window selects the matching frames from the untrimmed video at
        % analysis time, so the video never needs to be cut.
        if ~isempty(keptFrameIDs)
            cameras(c).frameWindow = [keptFrameIDs(1), keptFrameIDs(end)];
        else
            cameras(c).frameWindow = [NaN, NaN];
        end
    end
end
