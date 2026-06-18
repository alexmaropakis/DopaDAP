function outPath = extractVideoClip(videoPath, frameWindow, options)
    % extractVideoClip Cut a frame-accurate clip from a Bonsai .avi by frame range.
    %
    %   This is an OPTIONAL standalone helper, not part of the main pipeline. The
    %   pipeline never cuts video: it records the behavioral-window frame range in
    %   params.sync.frameWindow and selects those frames from the untrimmed video
    %   at analysis time. Use this only when you need a physical clip, e.g. to
    %   send a collaborator or to save storage.
    %
    %   outPath = extractVideoClip(videoPath, frameWindow) writes a clip spanning
    %   frameWindow = [firstFrame lastFrame] (1-based, inclusive) to a new file.
    %   Selection is by frame index, not time seek, so the cut stays aligned to
    %   the frame counter even when the video has variable frame timing.
    %
    %   Pass the frame window straight from the pipeline:
    %       fw = params.sync.frameWindow.cam1;
    %       extractVideoClip(aviPath, fw);
    %
    %   Options:
    %     outPath     output path (default: <video>_clip.<ext> beside the source)
    %     reEncode    true for frame-accurate re-encode (default true), false to
    %                 stream-copy (instant, lossless, but cuts only on keyframes
    %                 so the start may be off by a few frames — not for pose work)
    %     crf         x264 quality when re-encoding, lower is better (default 18)
    %     ffmpegPath  path to ffmpeg (default 'ffmpeg' on PC, homebrew on mac)

    arguments
        videoPath (1,1) string
        frameWindow (1,2) double
        options.outPath (1,1) string = ""
        options.reEncode (1,1) logical = true
        options.crf (1,1) double = 18
        options.ffmpegPath (1,1) string = ""
    end

    if ~isfile(videoPath)
        error('extractVideoClip:FileNotFound', ...
            'Could not find video: %s', char(videoPath));
    end
    if any(isnan(frameWindow))
        error('extractVideoClip:BadWindow', ...
            'frameWindow contains NaN; nothing to extract.');
    end

    firstFrame = round(frameWindow(1));
    lastFrame = round(frameWindow(2));
    assert(lastFrame >= firstFrame, 'frameWindow end precedes start.');

    [folder, name, ext] = fileparts(char(videoPath));
    if options.outPath == ""
        outPath = fullfile(folder, [name '_clip' ext]);
    else
        outPath = char(options.outPath);
    end

    if options.ffmpegPath ~= ""
        ffmpeg = char(options.ffmpegPath);
    elseif ispc
        ffmpeg = 'ffmpeg';
    else
        ffmpeg = '/opt/homebrew/bin/ffmpeg';
    end

    % Select frames by index. between(n, a, b) keeps frames a..b (0-based), so
    % convert from 1-based inclusive. setpts re-times the kept frames from zero.
    a = firstFrame - 1;
    b = lastFrame - 1;
    selectExpr = sprintf('select=between(n\\,%d\\,%d),setpts=N/FRAME_RATE/TB', a, b);

    if options.reEncode
        codecArgs = sprintf('-c:v libx264 -crf %d -preset fast -pix_fmt yuv420p', options.crf);
    else
        % Stream copy ignores the select filter; warn that this is keyframe-bound
        warning('extractVideoClip:StreamCopyApprox', ...
            'Stream copy cuts on keyframes; start may be off by a few frames.');
        codecArgs = '-c copy';
    end

    cmd = sprintf('%s -y -i %s -vf "%s" %s %s', ...
        shellQuote(ffmpeg), shellQuote(char(videoPath)), selectExpr, ...
        codecArgs, shellQuote(outPath));

    if ispc
        [status, msg] = dos(cmd);
    else
        [status, msg] = system(cmd);
    end

    if status ~= 0
        warning('extractVideoClip:FfmpegFailed', ...
            'ffmpeg failed (clip not written):\n%s', msg);
        outPath = '';
        return;
    end
    fprintf('Wrote clip: %s (frames %d-%d)\n', outPath, firstFrame, lastFrame);
end

function q = shellQuote(p)
    % shellQuote Quote a path for the shell, single-quoting and escaping safely.
    p = char(p);
    p = p(:).';
    sq = char(39);
    dq = char(34);
    q = [sq strrep(p, sq, [sq dq sq dq sq]) sq];
end
