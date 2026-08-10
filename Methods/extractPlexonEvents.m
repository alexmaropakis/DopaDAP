function eventTable = extractPlexonEvents(session,thisSessionParams,options)
arguments
    session struct
    thisSessionParams struct
    options.channelMap struct = defaultChannelMap()
    options.threshFrac double = [0.3,0.7]
    options.manualThresholds struct = struct()
    options.minEventSamples double = 2
    options.maxClusters double = 4
    options.plotChannels logical = false
    options.save logical = true
end

% Locate the .mat file inside this session's folder
matFiles = dir(fullfile(session.path, '*.mat'));
if isempty(matFiles)
    error('No .mat file found in session folder: %s', session.path);
elseif numel(matFiles) > 1
    warning('Multiple .mat files found in %s, using the first: %s', session.path, matFiles(1).name);
end
matFile = fullfile(matFiles(1).folder, matFiles(1).name);

% Paradigm determines ALL possible behavior channels for that paradigm
paradigmOptions = {'lever', 'licking'}; % 1 = lever, 2 = licking
paradigmName = paradigmOptions{thisSessionParams.paradigm};
signalToChannel = struct(); % signal name -> AI channel name
if isfield(options.channelMap.paradigm, paradigmName)
    paradigmMap = options.channelMap.paradigm.(paradigmName);
    behaviorSignals = fieldnames(paradigmMap);
    for i = 1:length(behaviorSignals)
        sig = behaviorSignals{i};
        signalToChannel.(sig) = paradigmMap.(sig);
    end
else
    warning('No channels mapped for paradigm %s -- skipping!!!', paradigmName);
end

% Opto flags each independently gate their own stim channel
optoFlags = {'redLED','blueLED','redLaser','blueLaser'};
for i = 1:length(optoFlags)
    sig = optoFlags{i};
    if thisSessionParams.(sig) % true = this opto channel is active this session
        if isfield(options.channelMap.opto, sig)
            signalToChannel.(sig) = options.channelMap.opto.(sig);
        else
            warning('No channel mapped for opto signal %s -- skipping!!!', sig);
        end
    end
end

signalsToExtract = fieldnames(signalToChannel);
channelList = struct2cell(signalToChannel)';
channelNames = signalsToExtract';

if length(unique(channelList)) < length(channelList)
    error(['Two or more signals in channelMap point to the same AI channel ', ...
           '(%s) -- fix defaultChannelMap() before continuing, or the ', ...
           'relabeling step below will misattribute events.'], strjoin(channelList, ', '));
end

disp(['************ Extracting events for ', session.name, ': ', strjoin(signalsToExtract, ', '), ' ************']);

% Run extraction, thresholding, timestamping
rawTable = extractPlexonEventsCore(matFile, channelList, ...
    threshFrac=options.threshFrac, ...
    manualThresholds=options.manualThresholds, ...
    minEventSamples=options.minEventSamples, ...
    maxClusters=options.maxClusters, ...
    plotChannels=options.plotChannels);

% Re-label AI channel names with their semantic names
eventTable = rawTable;
if ~isempty(eventTable)
    for i = 1:length(channelList)
        eventTable.channel(strcmp(eventTable.channel, channelList{i})) = channelNames(i);
    end
    eventTable = sortrows(eventTable, 'onsetTime');
end

% Save data
if options.save
    dataOutputName = fullfile(session.path, ['data_', session.name]);
    save(dataOutputName, 'eventTable', '-append');
    disp(['Finished! Saved eventTable to ', dataOutputName, '.mat']);
end

end

function map = defaultChannelMap()
% Edit to match actual Plexon rig wiring

% Behavior channels
map.paradigm.lever.lever      = 'AI07';
map.paradigm.licking.lickLeft  = 'AI03';
map.paradigm.licking.lickRight = 'AI04';

% Stim channels
map.opto.redLED    = 'AI02';
map.opto.blueLED   = 'AI06';
map.opto.blueLaser = 'AI01';
map.opto.redLaser  = 'AI08';

end