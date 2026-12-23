function [report, figs] = plotExperiment(sessions, options)
% plotExperiment  The whole cohort pooled: every metric compared across stim
% settings, the reward-history analysis with enough events to test, and the
% bout threshold checked against the data it is applied to.
%
% Figures written to the folder that contains the animal folders:
%
%   Experiment_ByStimSetting    every measure by the whole stim setting
%   Experiment_ByPower          every measure by power, averaging over duration
%   Experiment_ByPulseDuration  every measure by pulse duration, with the
%                               distributions behind them, one point per session
%   Experiment_ByPulseDuration_PerAnimal  the same, one point per animal
%   Experiment_Acquisition   presses and cumulative-press slope per session,
%                            one line / dot per mouse
%   Experiment_RewardHistory ILIa and ILIb pooled, where condition b is testable
%   Experiment_BoutCriterion the 2 s threshold against the pooled IRTs
%   Experiment_VsControl     the control animal against the rest, when one is
%                            named -- matched to the control's own stim setting.
%                            The control appears in no other cohort figure.
%
% BASELINE SESSIONS ARE DROPPED. A session that delivered no stim has no stim
% setting to group under, no latency to a stim that never came, and no rewarded
% presses at all, so it would sit in these figures as a "no stim" column that
% none of the comparisons are about. They are reported and removed; pass
% includeBaseline=true to keep them. This is not the same thing as a control
% ANIMAL, which did get stim and is handled below.
%
% A CONTROL ANIMAL, if one is named, is left out of every figure except
% Experiment_VsControl, which compares it against the rest at its own setting.
%
% Bars are mean +/- SEM across sessions with one point per session, as in the
% original LeverPress_Group_v2 analysis. Sessions of one mouse are not
% independent, so read the error bars with the number of animals in mind.
%
% INPUTS
%   sessions - struct array from loadSession, the whole cohort
%
% OPTIONS
%   boutThreshold_s - the threshold in use, which the criterion figure checks
%   controlAnimal   - left out of the cohort figures, given its own
%   includeBaseline - keep sessions that delivered no stim
%   outputDir       - defaults to the folder holding the animal folders
%   save            - write the figures to disk
%
% OUTPUTS
%   report - .irt_s pooled, .fit from boutCriterion, .modes_s, .trough_s,
%            .perAnimalCriterion_s, .animals, .summary (the per-session table)
%   figs   - the figure handles

arguments
    sessions struct
    options.boutThreshold_s double = 2
    options.controlAnimal (1,:) char = ''
    options.includeBaseline logical = false
    options.outputDir (1,:) char = ''
    options.save logical = true
end

%% Drop the sessions that delivered no stim
delivered = arrayfun(@(s) ~isempty(s.params.activeStim) && ...
    any(ismember(s.eventTable.channel, s.params.activeStim)), sessions);
if ~options.includeBaseline && ~all(delivered)
    fprintf('plotExperiment: dropping %d session(s) that delivered no stim:\n', sum(~delivered));
    fprintf('   %s\n', sessions(~delivered).name);
    sessions = sessions(delivered);
end
if isempty(sessions)
    error('plotExperiment: no session delivered stim -- nothing to compare.');
end

%% Split off the control animal: it only appears in Experiment_VsControl
allSessions = sessions;
[isControl, controlLabel] = controlSplit(string({sessions.animal}), options.controlAnimal);
if ~isempty(options.controlAnimal) && isempty(controlLabel)
    warning('plotExperiment: control animal "%s" is not among the sessions given.', ...
        options.controlAnimal);
end
sessions = sessions(~isControl);
if isempty(sessions)
    error('plotExperiment: only the control animal is left -- nothing to compare.');
end

outDir = options.outputDir;
if isempty(outDir)
    % The sessions sit in <root>/<animal>/<session>, so the cohort's own
    % folder is two levels up -- the same rule plotAnimal uses, one higher.
    outDir = fileparts(fileparts(sessions(1).path));
end

%% Pool the inter-response times, keeping track of who they came from
report.animals = unique(string({sessions.animal}), 'stable');
[~, animalIndex] = ismember(string({sessions.animal}), report.animals);
perAnimal = cell(numel(report.animals), 1);
report.irt_s = [];
report.boutThreshold_s = options.boutThreshold_s;

for s = 1:numel(sessions)
    metrics = sessionMetrics(sessions(s), options.boutThreshold_s);
    report.irt_s = [report.irt_s; metrics.irtAll_s];
    perAnimal{animalIndex(s)} = [perAnimal{animalIndex(s)}; metrics.irtAll_s];
end

fprintf('\nplotExperiment: %d session(s), %d animal(s), %d pooled inter-response times.\n', ...
    numel(sessions), numel(report.animals), numel(report.irt_s));
if numel(report.irt_s) < 50
    warning('plotExperiment: too few inter-response times to say anything about the cohort.');
    report.fit = boutCriterion(report.irt_s);
    figs = gobjects(1);
    return
end

%% Where the pooled distribution actually divides
[report.modes_s, report.trough_s] = distributionModes(report.irt_s, logspace(-2, 2, 161));
report.fit = boutCriterion(report.irt_s);
report.perAnimalCriterion_s = cellfun(@(irt) subsref(boutCriterion(irt), ...
    substruct('.', 'criterion_s')), perAnimal);

fprintf('   modes at %s s', strjoin(compose('%.2f', report.modes_s), ', '));
if ~isempty(report.trough_s)
    fprintf(', troughs at %s s', strjoin(compose('%.2f', report.trough_s), ', '));
end
fprintf('\n   two-exponential criterion %.2f s (broken stick %.2f s)\n', ...
    report.fit.criterion_s, report.fit.brokenStick_s);
fprintf('   per animal: %s s\n', strjoin(compose('%.2f', report.perAnimalCriterion_s'), ', '));
fprintf('   threshold in use %.2f s -- %.1f%% of intervals fall above it\n', ...
    options.boutThreshold_s, 100*mean(report.irt_s > options.boutThreshold_s));

%% One row per session, for the grouped comparisons
report.summary = animalMetrics(sessions, boutThreshold_s=options.boutThreshold_s);
report.controlAnimal = controlLabel;

%% The figures
figs = [ ...
    plotExperimentGroups(report.summary, 'condition', 'Stim Setting', ...
        outputDir=outDir, save=options.save), ...
    plotExperimentGroups(report.summary, 'power_mW', 'Power', unit='mW', ...
        outputDir=outDir, save=options.save), ...
    plotExperimentDuration(sessions, boutThreshold_s=options.boutThreshold_s, ...
        outputDir=outDir, save=options.save), ...
    plotExperimentDuration(sessions, boutThreshold_s=options.boutThreshold_s, ...
        perAnimal=true, outputDir=outDir, save=options.save), ...
    plotExperimentAcquisition(sessions, boutThreshold_s=options.boutThreshold_s, ...
        outputDir=outDir, save=options.save), ...
    plotExperimentReward(sessions, outputDir=outDir, save=options.save), ...
    plotExperimentCriterion(report, outputDir=outDir, save=options.save)];

if ~isempty(controlLabel)
    withControl = animalMetrics(allSessions, boutThreshold_s=options.boutThreshold_s);
    figs(end+1) = plotExperimentControl(withControl, controlLabel, ...
        outputDir=outDir, save=options.save);
end

if options.save
    fprintf('   figures written to %s\n', outDir);
end

end
