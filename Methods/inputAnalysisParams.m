function [Answer,Canceled] = inputAnalysisParams(sessionList,options)

arguments
    sessionList cell
    options.plotBehavior logical = true
end

Prompt = {'Session','plotBehavior'};
Formats(1,1).enable = 'inactive'; % SessionName, acts as a label
Formats(2,1).type = 'check'; % plotBehavior

% Create initial answer
DefAns = cell(size(Prompt,1),length(sessionList));
for s = 1:length(sessionList)
    % Session name
    dirsplit = strsplit(sessionList{s},filesep);
    sessionName = dirsplit{end}; clear dirsplit;
    DefAns{1,s} = sessionName(1:end-13);

    % Behavior parameters
    DefAns{2,s} = options.plotBehavior;

end
DefAns = cell2struct(DefAns,Prompt,1);
Prompt = repmat(Prompt',1,2);

% Create inputsdlg
Title = 'Enter analysis params:';
Options.AlignControls = 'on';
Options.CreateFcn = @(~,~,handles)celldisp(get(handles,'type'));
Options.DeleteFcn = @(~,~,handles)celldisp(get(handles,'type'));
[Answer,Canceled] = inputsdlg(Prompt,Title,Formats,DefAns,Options);

end