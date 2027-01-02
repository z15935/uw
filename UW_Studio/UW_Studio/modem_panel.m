function modem_panel(source,mode,processing,push)
choices={'导出当前语音波形和应用包','导出已知 100 帧波形','仅生成应用包（需厂商编码）','分析接收 WAV','还原厂商解包后的应用包'};
k=listdlg('ListString',choices,'SelectionMode','single','ListSize',[390 140], ...
    'PromptString',['当前 ' char(mode) '  ·  文件处理，不控制设备发射']);
if isempty(k), return; end
if k<=3
    fs=0;
    if k~=3
        a=inputdlg('填写已向设备方确认的 DAC 采样率 (Hz)，未知请取消','波形导出');
        if isempty(a), return; end
        fs=str2double(a{1}); assert(fs>0,'采样率无效');
    end
    if k==2, source="known"; processing='original'; end
    [folder,m]=modem_tx(source,mode,fs,processing);
    msgbox({folder,['接收参数 ' char(jsonencode(m))],'仅 UW_*.txt 供波形模式使用。app 不能直接上传。'},'文件已生成');
elseif k==4
    [n,d]=uigetfile('*.wav','选择原始 ADC 单通道 WAV');
    if isequal(n,0), return; end
    a=inputdlg({'总帧数（已知 100 帧测试两项留空）','尾帧有效语音点数'},'接收参数');
    if isempty(a), return; end
    shape=[];
    if ~all(cellfun(@isempty,a)), shape=str2double(a)'; end
    [s,folder]=modem_rx(fullfile(d,n),mode,shape,push);
    msgbox({folder,char(jsonencode(s))},'解调结果');
else
    folder=uigetdir(pwd,'选择仅含本轮应用包的文件夹');
    if isequal(folder,0), return; end
    modem_packets("unpack",folder);
    msgbox(fullfile(folder,'recovered.wav'),'重组完成');
end
end
