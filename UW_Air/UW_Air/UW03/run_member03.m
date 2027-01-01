function app = run_member03(initialWaveform)
%RUN_MEMBER03 Open member 03's MATLAB workbench. No signal is played on startup.
root = fileparts(mfilename('fullpath'));
addpath(root);
if nargin<1, initialWaveform=''; end
app = m03.app(root,initialWaveform);
end
