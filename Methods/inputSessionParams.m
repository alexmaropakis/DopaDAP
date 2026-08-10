function [Answer,Canceled] = inputSessionParams(sessionList,options)

arguments
    sessionList cell
    options.paradigm double = 1

    options.redLED logical = false
    options.blueLED logical = true
    options.redLaser logical = false
    options.blueLaser logical = false

    options.redLEDPower double = 1
    options.blueLEDPower double = 1
    options.redLaserPower double = 2
    options.blueLaserPower double = 2

    options.redLEDPulseDuration double = 500
    options.blueLEDPulseDuration double = 500
    options.redLaserPulseDuration double = 500
    options.blueLaserPulseDuration double = 500
end

Prompt = {'Session','Paradigm', ...
        'redLED','blueLED','blueLaser','redLaser', ...
        'redLEDPower','blueLEDPower', 'blueLaserPower', 'redLaserPower',...
        'redLEDPulseDuration','blueLEDPulseDuration','redLaserPulseDuration','blueLaserPulseDuration'};

Formats(1,1).enable = 'inactive'; % SessionName, acts as a label
Formats(2,1).style = 'popupmenu'; % Behavior paradigm
Formats(2,1).type = 'list';
Formats(2,1).items = {'lever', 'licking'};
Formats(3,1).type = 'check'; % redLED?
Formats(4,1).type = 'check'; % blueLED?
Formats(5,1).type = 'check'; % redLaser?
Formats(6,1).type = 'check'; % blueLaser?
Formats(7,1).type = 'edit'; % red LED power
Formats(8,1).type = 'edit'; % blue LED power
Formats(9,1).type = 'edit'; % red laser power
Formats(10,1).type = 'edit'; % blue laser power
Formats(11,1).type = 'edit'; % red LED duration
Formats(12,1).type = 'edit'; % blue LED duration
Formats(13,1).type = 'edit'; % red laser duration
Formats(14,1).type = 'edit'; % blue laser duration

% Create initial answer
DefAns = cell(size(Prompt,1), length(sessionList));
for s = 1:length(sessionList)
    % Session name
    dirsplit = strsplit(sessionList{s},filesep);
    sessionName = dirsplit{end}; clear dirsplit;
    DefAns{1,s} = sessionName(1:end-13);

    % Behavior parameters
    DefAns{2,s} = options.paradigm; % licking or lever, determines which input channels for beh analysis
    DefAns{3,s} = options.redLED;
    DefAns{4,s} = options.blueLED;
    DefAns{5,s} = options.redLaser;
    DefAns{6,s} = options.blueLaser;

    % Opto parameters
    DefAns{7,s} = num2str(options.redLEDPower);
    DefAns{8,s} = num2str(options.blueLEDPower);
    DefAns{9,s} = num2str(options.redLaserPower);
    DefAns{10,s} = num2str(options.blueLaserPower);

    DefAns{11,s} = num2str(options.redLEDPulseDuration);
    DefAns{12,s} = num2str(options.blueLEDPulseDuration);
    DefAns{13,s} = num2str(options.redLaserPulseDuration);
    DefAns{14,s} = num2str(options.blueLaserPulseDuration);

end
DefAns = cell2struct(DefAns,Prompt,1);
Prompt = repmat(Prompt',1,2);

% Create inputsdlg
Title = 'Enter session params';
Options.AlignControls = 'on';
Options.CreateFcn = @(~,~,handles)celldisp(get(handles,'type'));
Options.DeleteFcn = @(~,~,handles)celldisp(get(handles,'type'));
[Answer,Canceled] = inputsdlg(Prompt,Title,Formats,DefAns,Options);

end