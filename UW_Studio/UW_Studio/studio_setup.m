function root = studio_setup
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root,'UW01','代码'));
for k = 2:5
    addpath(fullfile(root,sprintf('UW%02d',k)));
end
assert(strcmpi(which('uw05_adpcm'),fullfile(root,'UW05','uw05_adpcm.m')),'请在 UW_Studio 根目录启动。');
end
