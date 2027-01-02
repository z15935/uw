function [stats,out]=modem_rx(file,mode,shape,send06)
arguments
    file (1,1) string
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])}
    shape double=[]
    send06 (1,1) logical=false
end
root=studio_setup;
[x,fs]=audioread(file);
assert(iscolumn(x) && fs>=40000 && fs<=384000,'需要单通道原始水声录音，40 至 384 kHz');
if ~isempty(shape)
    validateattributes(shape,{'double'},{'positive','integer','finite','numel',2});
    assert(shape(1)<=65536 && shape(2)<=800);
end
y=uw02src.resample_audio(x,fs,48000);
if ~isfolder(fullfile(root,'captures')), mkdir(fullfile(root,'captures')); end
tmp=[tempname(fullfile(root,'captures')) '.wav'];
audiowrite(tmp,y,48000,'BitsPerSample',24);
guard=onCleanup(@()delete(tmp));
[stats,out]=pool_rx(tmp,mode,numel(x)/fs,shape);
copyfile(file,fullfile(out,'original_adc.wav'));
disp(out);
if ~isempty(shape) && stats.lost==0
    [~,sid]=fileparts(out);
    [~,lines]=team_receive(out,"POOL_"+sid,send06,"pool");
    disp(lines);
elseif ~isempty(shape)
    warning('存在丢帧，仅保存补偿音频和帧记录，未推送身份字幕。');
end
end
