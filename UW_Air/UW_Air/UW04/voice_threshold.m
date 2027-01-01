function t = voice_threshold
file = fullfile(fileparts(mfilename('fullpath')),'speaker_templates.mat');
t = 0.93;
if isfile(file) && ismember('threshold',who('-file',file))
    data = load(file,'threshold');
    t = data.threshold;
end
end
