function run_part01_demo(mode)
%RUN_PART01_DEMO Run the Part 01 capture/denoise demo.
%   run_part01_demo() uses spectral subtraction.
%   run_part01_demo('original') bypasses denoising for the baseline.
if nargin < 1 || isempty(mode)
    mode = 'spectral';
end
root = fileparts(mfilename('fullpath'));
resultDir = fullfile(root, '运行结果', [char(mode) '_模式']);
if ~exist(resultDir, 'dir')
    mkdir(resultDir);
end
result = part01_capture_demo(8, resultDir, mode); %#ok<NASGU>
end
