function [folder,meta] = modem_tx(source,mode,fsDAC,processing)
% fsDAC=0 仅生成应用包。source="known" 为已知100帧。
arguments
    source (1,1) string
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])}
    fsDAC (1,1) double {mustBeInteger,mustBeNonnegative}
    processing (1,1) string {mustBeMember(processing,["original","spectral","neural"])}="original"
end
root=studio_setup;
assert(fsDAC==0 || (fsDAC>=40000 && fsDAC<=384000),'需确认 DAC 采样率，本工具支持 40000 至 384000 Hz。');
id=char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
folder=fullfile(root,'captures',['TX_' id]);
mkdir(folder);
meta=struct('mode',mode,'fsDAC',fsDAC,'voiceShape',[],'packets',0);
if source=="known"
    assert(fsDAC>0);
    wav=fullfile(root,'UW02','known',mode+"_100.wav");
else
    y=studio_read(source,16000);
    part01_capture_demo(numel(y)/16000,folder,char(processing),y);
    input=fullfile(folder,'part01_frames.mat');
    r=run02(input,folder);
    meta.voiceShape=[r.frameCount r.lastSamples];
    wav=fullfile(folder,mode+"_speech.wav");
    x=uw02_input(input,'speech');
    meta.packets=modem_packets("pack",fullfile(folder,'app'),x);
end
if fsDAC>0
    [w,fs]=audioread(wav);
    assert(fs==48000 && iscolumn(w));
    w=uw02src.resample_audio(w,fs,fsDAC);
    w=w*(0.5/max(abs(w)));
    meta.seconds=numel(w)/fsDAC;
    meta.samples=numel(w);
    fid=fopen(fullfile(folder,"UW_"+id+".txt"),'wb','ieee-le');
    assert(fid>=0); guard=onCleanup(@()fclose(fid));
    assert(fwrite(fid,w,'single')==numel(w)); clear guard
end
writelines(string(jsonencode(meta)),fullfile(folder,'transfer.json'));
disp(meta); disp(folder);
end
