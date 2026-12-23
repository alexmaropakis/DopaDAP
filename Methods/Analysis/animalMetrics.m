function days = animalMetrics(sessions, options)
% animalMetrics  One row per session: who, when, the stim settings, and every
% measure in animalMetricDefinitions (from sessionBehavior), sorted by date.

arguments
    sessions struct
    options.boutThreshold_s double = 2
end

definitions = animalMetricDefinitions();
rows = cell(numel(sessions), 1);
for s = 1:numel(sessions)
    session = sessions(s);
    measured = sessionBehavior(session, options.boutThreshold_s);
    row = table(session.date, string(session.animal), string(session.name), ...
        value(session.params.power_mW), value(session.params.pulseDuration_ms), ...
        string(conditionLabel(session.params)), ...
        'VariableNames', {'date', 'animal', 'sessionName', 'power_mW', 'pulseDuration_ms', 'condition'});
    for d = 1:numel(definitions)
        row.(definitions(d).field) = measured.(definitions(d).field);
    end
    rows{s} = row;
end
days = sortrows(vertcat(rows{:}), 'date');
end

function label = conditionLabel(params)
params.delay_ms = []; % never varies within an animal here
parts = stimSettings(params);
if isempty(parts)
    label = 'no stim';
else
    label = strjoin(parts, ' / ');
end
end

function out = value(in)
if isempty(in)
    out = NaN;
else
    out = in;
end
end
