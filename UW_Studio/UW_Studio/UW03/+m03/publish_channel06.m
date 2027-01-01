function [reply,message]=publish_channel06(report,sid,options)
%PUBLISH_CHANNEL06 Send explicitly labeled simulation status, never link CRC rates.
if nargin<3, c=m03.defaults; options=c.receiver06; end
assert(isstruct(report) && isfield(report,'parameters') && isfield(report,'model'), ...
    'm03:UW06Channel','Expected a member03 channel report.');
p=report.parameters; fields=containers.Map('KeyType','char','ValueType','any');
fields('03信道来源')='离线软件仿真，非水池实测';
fields('03信道模型')=report.model;
fields('03输入参考SNR_dB')=p.snrDb;
fields('03衰减_dB')=p.attenuationDb;
fields('03多径延时_ms')=mat2str(p.delaysMs);
fields('03路径增益')=mat2str(p.gains);
fields('03随机种子')=p.seed;
fields('03输出峰值')=report.outputPeak;
fields('03超幅采样')=report.outsideUnitRange;
if isfinite(report.measuredSnrDb), fields('03输出实测SNR_dB')=report.measuredSnrDb;
else, fields('03输出实测SNR_dB')=num2str(report.measuredSnrDb); end
if ~isfinite(p.snrDb), fields('03输入参考SNR_dB')=num2str(p.snrDb); end
[reply,request]=m03.uw06_http('status',sid,fields,options);
message=struct('sid',char(sid),'type','status','fields',fields,'request',request);
end
