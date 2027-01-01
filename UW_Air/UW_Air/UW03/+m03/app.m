function fig = app(root,initialWaveform)
%APP Member 03 workbench. Hardware output requires explicit configuration.
if nargin<1, root=fileparts(fileparts(mfilename('fullpath'))); end
if nargin<2, initialWaveform=''; end
c=m03.defaults;
state=struct('x',[],'fs',[],'rx',[],'channelMeta',[], ...
    'db',[],'player',[],'cancel',false,'busy',false,'source','','inputMeta',struct, ...
    'lastMusicEvent',[]);
session=fullfile(root,'results',char(datetime('now','Format','yyyyMMdd_HHmmss')));
if ~isfolder(session), mkdir(session); end
fig=uifigure('Name','成员03 | 水声发射与听歌识曲 MATLAB','Position',[80 60 1220 830], ...
    'Color',[.96 .975 .985],'CloseRequestFcn',@closeApp);
main=uigridlayout(fig,[3 1]); main.RowHeight={58,'1x',116};
main.Padding=[16 12 16 12]; main.RowSpacing=10;
head=uigridlayout(main,[1 3]); head.ColumnWidth={'1x',260,130}; head.Padding=[0 0 0 0];
uilabel(head,'Text','成员 03  /  发射 · 信道 · 本地识曲','FontSize',22,'FontWeight','bold', ...
    'FontColor',[.03 .24 .32]);
pool=uicheckbox(head,'Text','水池模式：禁用全部 UDP','Value',true,'ValueChangedFcn',@setPool);
uibutton(head,'Text','停止当前操作','ButtonPushedFcn',@stopAll);
tabs=uitabgroup(main);
txTab=uitab(tabs,'Title','1 发射与扫频');
channelTab=uitab(tabs,'Title','2 信道参数');
udpTab=uitab(tabs,'Title','3 UDP 联调');
musicTab=uitab(tabs,'Title','4 听歌识曲');
receiverTab=uitab(tabs,'Title','5 对接成员06');
logBox=uitextarea(main,'Editable','off','FontName','Consolas','FontSize',11,'Value', ...
    {'就绪。启动不会播放声音。先导入成员02波形，或使用“生成扫频”。'; ...
     '曲库为空：请导入本地授权音频。水声设备参数须按实际设备配置。'});

% Transmit and sweep page.
txGrid=uigridlayout(txTab,[1 2]); txGrid.ColumnWidth={370,'1x'};
left=uigridlayout(txGrid,[13 2]); left.ColumnWidth={138,'1x'};
left.RowHeight={30,30,30,30,30,30,30,30,30,30,30,42,'1x'};
left.RowSpacing=5; left.Padding=[5 5 5 5];
btn=uibutton(left,'Text','导入02波形 MAT/WAV','ButtonPushedFcn',@(s,e)guard(@loadTx)); btn.Layout.Column=[1 2];
uilabel(left,'Text','设备输出');
deviceDrop=uidropdown(left,'Items',{'系统默认 (-1)'},'ItemsData',-1);
try
    devices=audiodevinfo;
    if ~isempty(devices.output)
        deviceDrop.Items=[{'系统默认 (-1)'} {devices.output.Name}];
        deviceDrop.ItemsData=[-1 [devices.output.ID]];
    end
catch problem
    appendLog(['设备枚举：' problem.message]);
end
uilabel(left,'Text','设备采样率 / Hz'); sampleRate=uieditfield(left,'numeric','Value',48000,'Limits',[1000 384000],'ValueDisplayFormat','%.0f');
uilabel(left,'Text','确认频带下限 / Hz'); minHz=uieditfield(left,'numeric','Value',1000,'Limits',[1 190000],'ValueDisplayFormat','%.0f');
uilabel(left,'Text','确认频带上限 / Hz'); maxHz=uieditfield(left,'numeric','Value',6000,'Limits',[2 191000],'ValueDisplayFormat','%.0f');
uilabel(left,'Text','软件幅度上限 (0~1)'); amplitude=uieditfield(left,'numeric','Value',.05,'Limits',[.001 1]);
uilabel(left,'Text','扫频时长 / 秒'); sweepSeconds=uieditfield(left,'numeric','Value',3,'Limits',[.1 60]);
btn=uibutton(left,'Text','生成扫频（不播放）','ButtonPushedFcn',@(s,e)guard(@generateSweep)); btn.Layout.Column=[1 2];
btn=uibutton(left,'Text','显式缩放至上述幅度','ButtonPushedFcn',@(s,e)guard(@scaleTx)); btn.Layout.Column=[1 2];
confirmed=uicheckbox(left,'Text','已核对设备说明、接口和实际频带','Value',false); confirmed.Layout.Column=[1 2];
uibutton(left,'Text','开始物理输出','ButtonPushedFcn',@(s,e)guard(@playTx));
uibutton(left,'Text','保存波形/参数','ButtonPushedFcn',@(s,e)guard(@saveTx));
btn=uibutton(left,'Text','导入04扫频录音 → 分析相对频响','ButtonPushedFcn',@(s,e)guard(@analyzeSweep)); btn.Layout.Column=[1 2];
notice=uitextarea(left,'Editable','off','Value',{'频带数值只是界面示例，不代表实际设备。'; ...
    '波形幅度不是声压、输出电压或额定功率。';'数字采集/专用SDK设备：替换 play_wave 接口。'}); notice.Layout.Column=[1 2];
plots=uigridlayout(txGrid,[2 1]); timeAxes=uiaxes(plots); spectrumAxes=uiaxes(plots);
title(timeAxes,'等待导入调制波形'); title(spectrumAxes,'频谱');

% Channel simulation page.
channelGrid=uigridlayout(channelTab,[1 2]); channelGrid.ColumnWidth={370,'1x'};
chLeft=uigridlayout(channelGrid,[9 2]); chLeft.ColumnWidth={155,'1x'};
chLeft.RowHeight={34,34,34,34,34,34,36,36,'1x'};
uilabel(chLeft,'Text','输入参考 SNR / dB'); snrEdit=uieditfield(chLeft,'numeric','Value',25,'Limits',[-40 100]);
uilabel(chLeft,'Text','衰减 / dB'); attenuation=uieditfield(chLeft,'numeric','Value',6,'Limits',[0 120]);
uilabel(chLeft,'Text','多径延时 / ms'); delays=uieditfield(chLeft,'text','Value','0 3 8');
uilabel(chLeft,'Text','路径增益'); gains=uieditfield(chLeft,'text','Value','1 0.45 0.2');
uilabel(chLeft,'Text','随机种子'); seed=uieditfield(chLeft,'numeric','Value',20261230,'Limits',[0 2^32-1],'ValueDisplayFormat','%.0f');
btn=uibutton(chLeft,'Text','对当前发送波形仿真','ButtonPushedFcn',@(s,e)guard(@simulate)); btn.Layout.Column=[1 2];
btn=uibutton(chLeft,'Text','保存04输入及仿真参数','ButtonPushedFcn',@(s,e)guard(@saveChannel)); btn.Layout.Column=[1 2];
channelStatus=uilabel(chLeft,'Text','尚未运行','WordWrap','on'); channelStatus.Layout.Column=[1 2];
note=uitextarea(chLeft,'Editable','off','Value',{'模型：离散延时多径 + 幅度衰减 + 白噪声。'; ...
    'SNR以原始输入RMS为参考。提高衰减不会同步降低噪声。'; ...
    '保留卷积尾部，不自动归一化。';'未模拟多普勒、时变信道或换能器响应。'; ...
    '仿真波形交给04同步、05解调；不能直接用于识曲。'}); note.Layout.Column=[1 2];
chPlots=uigridlayout(channelGrid,[2 1]); chTime=uiaxes(chPlots); chSpectrum=uiaxes(chPlots);

% UDP page. Full software bypass is disabled by pool mode.
ug=uigridlayout(udpTab,[9 2]); ug.ColumnWidth={240,'1x'};
ug.RowHeight={40,34,34,34,34,42,42,70,'1x'};
udpMode=uilabel(ug,'Text','当前：水池模式，UDP 已禁用','FontWeight','bold','FontColor',[.65 .20 .08]); udpMode.Layout.Column=[1 2];
uilabel(ug,'Text','目标主机（仅实验室）'); host=uieditfield(ug,'text','Value','127.0.0.1');
uilabel(ug,'Text','UDP端口'); port=uieditfield(ug,'numeric','Value',23003,'Limits',[1024 65535],'ValueDisplayFormat','%.0f');
uilabel(ug,'Text','接收总超时 / 秒'); timeout=uieditfield(ug,'numeric','Value',c.udp.timeoutSeconds,'Limits',[1 600]);
uilabel(ug,'Text','发送间隔 / 毫秒'); pace=uieditfield(ug,'numeric','Value',1,'Limits',[0 100]);
sendButton=uibutton(ug,'Text','发送当前02波形','Enable','off','ButtonPushedFcn',@(s,e)guard(@sendUdp));
receiveButton=uibutton(ug,'Text','接收并保存04输入','Enable','off','ButtonPushedFcn',@(s,e)guard(@receiveUdp));
cancelButton=uibutton(ug,'Text','取消 UDP 操作','ButtonPushedFcn',@cancelUdp); cancelButton.Layout.Column=[1 2];
udpStatus=uitextarea(ug,'Editable','off','Value',{'先启动B端接收，再启动A端发送。'; ...
    'UDP只用于实验室联调，不代表水声链路验证。';'有缺包时仅保存带缺失标记的 partial.mat，不伪造完整波形。'}); udpStatus.Layout.Column=[1 2];
proto=uitextarea(ug,'Editable','off','Value',{'协议：M03W v1，float32大端，256采样/包，CRC32、会话号、序号和偏移。'; ...
    '支持乱序/重复检查；无重传、无确认，发送完成不等于接收成功。'; ...
    '仿真操作只在“信道参数”页显式触发，网络传输本身不会改变波形。'; ...
    '池测请关闭Wi-Fi/蓝牙/跨端网线，并勾选顶部水池模式。'}); proto.Layout.Column=[1 2];

% Fingerprint page.
mg=uigridlayout(musicTab,[8 2]); mg.ColumnWidth={340,'1x'};
mg.RowHeight={36,36,36,36,36,60,'1x',45};
uibutton(mg,'Text','选择本地曲库目录并建库','ButtonPushedFcn',@(s,e)guard(@buildLibrary));
libraryStatus=uilabel(mg,'Text','尚无曲库。示例项目不附带音乐文件。','WordWrap','on');
uibutton(mg,'Text','加载已有指纹库 MAT','ButtonPushedFcn',@(s,e)guard(@loadLibrary));
uilabel(mg,'Text','音频文件名建议：歌手 - 曲名.wav');
uilabel(mg,'Text','最低一致投票数'); minVotes=uieditfield(mg,'numeric','Value',c.matcher.minVotes,'Limits',[1 100000]);
uilabel(mg,'Text','最低锚点覆盖率'); coverage=uieditfield(mg,'numeric','Value',c.matcher.minCoverage,'Limits',[0 1]);
uibutton(mg,'Text','导入05音频/JSONL并识曲','ButtonPushedFcn',@(s,e)guard(@identify));
uibutton(mg,'Text','按CSV盲测并导出统计','ButtonPushedFcn',@(s,e)guard(@evaluateMusic));
musicResult=uilabel(mg,'Text','等待成员05恢复后的音频','FontSize',18,'FontWeight','bold','WordWrap','on'); musicResult.Layout.Column=[1 2];
ranking=uitable(mg,'ColumnName',{'候选曲名','一致投票','不同锚点'},'Data',cell(0,3)); ranking.Layout.Column=[1 2];
musicNote=uilabel(mg,'Text','分数为锚点覆盖率，不是概率；阈值须用独立库内/库外录音校准。识别仅消费05恢复音频。','WordWrap','on'); musicNote.Layout.Column=[1 2];

% Receiver06 page: B-computer loopback only, independent of inter-computer UDP.
rg=uigridlayout(receiverTab,[8 2]); rg.ColumnWidth={260,'1x'};
rg.RowHeight={58,34,34,40,40,40,70,'1x'};
receiverNote=uilabel(rg,'Text','本页只调用电脑B本机的06接收台；水池模式仍可使用。不会连接另一台电脑。', ...
    'WordWrap','on','FontWeight','bold'); receiverNote.Layout.Column=[1 2];
uilabel(rg,'Text','06接收台会话 sid'); sid06=uieditfield(rg,'text','Value',c.receiver06.sid);
uilabel(rg,'Text','本机 HTTP 端口'); port06=uieditfield(rg,'numeric','Value',c.receiver06.port, ...
    'Limits',[1 65535],'ValueDisplayFormat','%.0f');
button=uibutton(rg,'Text','检查06接收台状态','ButtonPushedFcn',@(s,e)guard(@checkReceiver)); button.Layout.Column=[1 2];
button=uibutton(rg,'Text','提交最近识曲结果','ButtonPushedFcn',@(s,e)guard(@publishMusic)); button.Layout.Column=[1 2];
button=uibutton(rg,'Text','提交当前信道仿真参数','ButtonPushedFcn',@(s,e)guard(@publishChannel)); button.Layout.Column=[1 2];
uidNote=uilabel(rg,'Text','03使用06已定义的 status 消息，不写字幕或身份。sid须与05/06约定一致；识曲片段编号不冒充05的句子uid。', ...
    'WordWrap','on'); uidNote.Layout.Column=[1 2];
receiverStatus=uitextarea(rg,'Editable','off','Value',{'尚未调用06接收台。'; ...
    '先让06启动完整接收台并新建同一会话，再点击检查。'; ...
    '成员06本次包只有Python客户端和说明，未包含完整接收台。'; ...
    '发布动作由按钮显式触发，不自动重试或阻塞05的音频播放。'}); receiverStatus.Layout.Column=[1 2];
fig.UserData=struct('tabs',tabs,'root',root,'session',session);
if ~isempty(initialWaveform), guard(@()acceptWave(initialWaveform)); end

    function guard(action)
        if state.busy, appendLog('当前操作未完成，请先等待或停止。'); return; end
        state.busy=true; state.cancel=false;
        try
            action();
        catch problem
            state.busy=false;
            appendLog(['错误：' problem.message]);
            if isvalid(fig), uialert(fig,problem.message,'操作未完成','Icon','error'); end
        end
        state.busy=false;
    end
    function appendLog(message)
        if ~exist('logBox','var') || isempty(logBox) || ~isvalid(logBox), return; end
        lines=logBox.Value;
        if ischar(lines), lines={lines}; end
        lines=[lines;{[char(datetime('now','Format','HH:mm:ss')) '  ' char(message)]}];
        logBox.Value=lines(max(1,end-119):end); drawnow limitrate;
    end
    function needTx
        assert(~isempty(state.x),'m03:NoWaveform','请先导入或生成发送波形。');
    end
    function loadTx
        [name,path]=uigetfile({'*.mat;*.wav;*.flac','波形 MAT/WAV/FLAC'});
        if isequal(name,0), return; end
        acceptWave(fullfile(path,name));
    end
    function acceptWave(file)
        [state.x,state.fs,meta]=m03.read_wave(file);
        state.source=char(file); state.rx=[]; state.channelMeta=[]; state.inputMeta=meta;
        m03.plot_wave(timeAxes,spectrumAxes,state.x,state.fs);
        appendLog(sprintf('已读入 %d 采样，%d Hz，峰值 %.4g。',numel(state.x),state.fs,meta.peak));
        if isfield(meta,'fc')
            appendLog(sprintf('02载频 %.0f Hz；请按实际设备核对通带，当前设备参数不会自动确认。',meta.fc));
        end
    end
    function generateSweep
        [state.x,meta]=m03.make_sweep(sampleRate.Value,minHz.Value,maxHz.Value,sweepSeconds.Value,amplitude.Value);
        state.fs=sampleRate.Value; state.source='generated_nonmusical_sweep';
        state.rx=[]; state.channelMeta=[]; state.inputMeta=meta;
        m03.plot_wave(timeAxes,spectrumAxes,state.x,state.fs);
        m03.save_wave(fullfile(session,'sweep_probe'),state.x,state.fs,meta);
        appendLog('扫频已生成并保存，尚未输出。请先核对真实设备频带。');
    end
    function scaleTx
        needTx; peak=max(abs(state.x));
        assert(peak>0,'m03:Silent','当前波形为静音。');
        divisor=peak/amplitude.Value; state.x=state.x/divisor;
        state.rx=[]; state.channelMeta=[];
        m03.plot_wave(timeAxes,spectrumAxes,state.x,state.fs);
        appendLog(sprintf('显式缩放 divisor=%.8g，输出峰值=%.4g。',divisor,max(abs(state.x))));
    end
    function playTx
        needTx; d=c.device; d.confirmed=confirmed.Value;
        d.sampleRate=sampleRate.Value; d.minHz=minHz.Value; d.maxHz=maxHz.Value;
        d.maxAmplitude=amplitude.Value; d.outputId=deviceDrop.Value;
        if ~isempty(state.player), stop(state.player); end
        state.player=m03.play_wave(state.x,state.fs,d);
        m03.write_json(fullfile(session,'last_output_device.json'),d);
        appendLog('已按所选声卡接口启动物理输出。停止按钮可中断。');
    end
    function saveTx
        needTx;
        meta=struct('source',state.source,'kind','member02_modulated_waveform','upstream',state.inputMeta);
        m03.export_uw04(fullfile(session,'tx_waveform'),state.x,state.fs,meta);
        appendLog(['波形已保存到 ' session]);
    end
    function analyzeSweep
        needTx; [name,path]=uigetfile({'*.mat;*.wav;*.flac','成员04扫频录音'});
        if isequal(name,0), return; end
        [rx,fs]=m03.read_wave(fullfile(path,name));
        assert(fs==state.fs,'m03:SweepRate','收发扫频采样率须一致，先按约定重采样。');
        r=m03.analyze_sweep(state.x,rx,fs,[minHz.Value maxHz.Value]);
        tableData=table(r.frequencyHz,r.gainDb,r.relativeDb,r.coherence,r.valid, ...
            'VariableNames',{'frequencyHz','gainDb','relativeDb','coherence','valid'});
        writetable(tableData,fullfile(session,'sweep_response.csv'));
        save(fullfile(session,'sweep_response.mat'),'r');
        plot(spectrumAxes,r.frequencyHz(r.valid),r.relativeDb(r.valid));
        title(spectrumAxes,'扫频相对频响 / 非声压标定'); ylabel(spectrumAxes,'Relative response (dB)'); grid(spectrumAxes,'on');
        appendLog(sprintf('扫频对齐延迟 %.4f s；已保存相对频响。',r.delaySeconds));
    end
    function p=channelParameters
        p=c.channel; p.snrDb=snrEdit.Value; p.attenuationDb=attenuation.Value;
        p.delaysMs=parseNumbers(delays.Value); p.gains=parseNumbers(gains.Value); p.seed=seed.Value;
    end
    function simulate
        needTx;
        [state.rx,state.channelMeta]=m03.channel(state.x,state.fs,channelParameters);
        state.channelMeta.source=state.source;
        state.channelMeta.upstream=state.inputMeta;
        m03.plot_wave(chTime,chSpectrum,state.rx,state.fs);
        channelStatus.Text=sprintf('输出峰值 %.4g；超出 ±1 的采样 %d；实际SNR %.2f dB', ...
            state.channelMeta.outputPeak,state.channelMeta.outsideUnitRange,state.channelMeta.measuredSnrDb);
        appendLog('信道仿真完成：保留原始幅度及多径尾部。');
    end
    function saveChannel
        assert(~isempty(state.rx),'m03:NoChannel','请先运行信道仿真。');
        m03.export_uw04(fullfile(session,'member04_channel_input'),state.rx,state.fs,state.channelMeta);
        appendLog(['04输入已保存：' session]);
    end
    function setPool(~,~)
        c.poolMode=pool.Value;
        if c.poolMode
            state.cancel=true; sendButton.Enable='off'; receiveButton.Enable='off';
            udpMode.Text='当前：水池模式，UDP 已禁用';
        else
            sendButton.Enable='on'; receiveButton.Enable='on';
            udpMode.Text='当前：实验室 UDP 模式，不作为水声验收';
        end
        appendLog(udpMode.Text);
    end
    function cfg=networkParameters
        cfg=c; cfg.poolMode=pool.Value; cfg.udp.host=host.Value;
        cfg.udp.port=port.Value; cfg.udp.timeoutSeconds=timeout.Value;
        cfg.udp.paceSeconds=pace.Value/1000;
    end
    function sendUdp
        needTx;
        r=m03.udp_send(state.x,state.fs,networkParameters,@cancelled);
        m03.write_json(fullfile(session,'udp_send.json'),r);
        udpStatus.Value=splitlines(jsonencode(r,PrettyPrint=true));
        appendLog('UDP发送操作结束。请以接收端完整性报告判断结果。');
    end
    function receiveUdp
        appendLog('UDP等待中：请从另一端发送，或点击取消。');
        stem=fullfile(session,'member04_udp_input');
        [x,fs,r]=m03.udp_receive(networkParameters,stem,@cancelled);
        if r.complete, m03.export_uw04(stem,x,fs,r); end
        udpStatus.Value=splitlines(jsonencode(r,PrettyPrint=true));
        appendLog(sprintf('UDP接收结束：complete=%d，缺失采样=%d。',r.complete,r.missingSamples));
    end
    function value=cancelled
        value=state.cancel || ~isvalid(fig) || pool.Value;
    end
    function cancelUdp(~,~)
        state.cancel=true;
    end
    function buildLibrary
        folder=uigetdir(root,'选择本地授权音频目录'); if isequal(folder,0), return; end
        appendLog('正在建库；请等待。');
        state.db=m03.build_library(folder,fullfile(session,'music_library.mat'),c.fingerprint);
        libraryStatus.Text=sprintf('曲库：%d首，%d个指纹',numel(state.db.tracks),numel(state.db.hash));
        appendLog(libraryStatus.Text);
    end
    function loadLibrary
        [name,path]=uigetfile('*.mat','选择包含 db 的指纹库'); if isequal(name,0), return; end
        s=load(fullfile(path,name),'db');
        assert(isfield(s,'db') && isfield(s.db,'hash'),'m03:Library','不是有效的本地指纹库。');
        state.db=s.db; libraryStatus.Text=sprintf('曲库：%d首',numel(state.db.tracks));
    end
    function opt=matchOptions
        opt=c.matcher; opt.minVotes=minVotes.Value; opt.minCoverage=coverage.Value;
    end
    function identify
        assert(~isempty(state.db),'m03:NoLibrary','请先建库或加载库。');
        [name,path]=uigetfile({'*.jsonl;*.mat;*.wav;*.flac','成员05 JSONL/恢复音频'}); if isequal(name,0), return; end
        file=fullfile(path,name); [~,~,ext]=fileparts(file);
        if strcmpi(ext,'.jsonl')
            [events,audioSession]=m03.recognize_uw05(state.db,file,matchOptions);
            assert(~isempty(events),'m03:UW05NoValidAudio','事件中没有可识别的连续有效音频。');
            m03.write_json(fullfile(session,'last_music_events.json'),events);
            durations=[events.endSeconds]-[events.startSeconds];
            [~,longest]=max(durations); event=events(longest);
            appendLog(sprintf('05会话 %s；有效连续段 %d；补偿块 %d；显示最长段。', ...
                audioSession.sessionId,numel(events),audioSession.concealedBlocks));
        else
            [x,fs]=m03.read_wave(file);
            event=m03.recognize_recovered(state.db,x,fs,name,0,matchOptions);
        end
        r=event.result;
        state.lastMusicEvent=event;
        musicResult.Text=sprintf('%s  |  覆盖率 %.1f%%  |  一致投票 %d  |  耗时 %.3f s', ...
            r.title,100*r.score,r.votes,r.elapsedSeconds);
        data=cell(numel(r.ranking),3);
        for k=1:numel(r.ranking)
            item=r.ranking(k); data(k,:)={state.db.tracks(item.trackId).title,item.votes,item.anchors};
        end
        ranking.Data=data;
        m03.write_json(fullfile(session,'last_music_event.json'),event);
        appendLog(['识曲结果：' r.title '；原因：' r.reason]);
    end
    function evaluateMusic
        assert(~isempty(state.db),'m03:NoLibrary','请先建库或加载库。');
        [name,path]=uigetfile('*.csv','盲测清单 file,expectedTitle'); if isequal(name,0), return; end
        r=m03.evaluate_music(state.db,fullfile(path,name),session,matchOptions);
        appendLog(sprintf('盲测完成：库内正确率 %.1f%%，库外误认 %d。',100*r.knownAccuracy,r.unknownFalseAccepts));
    end
    function options=receiverOptions
        options=c.receiver06; options.port=port06.Value;
    end
    function checkReceiver
        [reply,request]=m03.uw06_http('state',sid06.Value,[],receiverOptions);
        receiverStatus.Value=splitlines(jsonencode(reply,PrettyPrint=true));
        m03.write_json(fullfile(session,'receiver06_state_check.json'),request);
        appendLog('06本机接口已响应；请在06界面核对所选会话。');
    end
    function publishMusic
        assert(~isempty(state.lastMusicEvent),'m03:UW06NoMusic','请先在识曲页处理05恢复音频。');
        [reply,message]=m03.publish_music06(state.lastMusicEvent,sid06.Value,receiverOptions);
        m03.write_json(fullfile(session,'receiver06_last_music_status.json'),message);
        receiverStatus.Value=splitlines(jsonencode(reply,PrettyPrint=true));
        appendLog('已向06本机接收台提交最近识曲结果；未知不会发布候选曲名。');
    end
    function publishChannel
        assert(~isempty(state.channelMeta),'m03:UW06NoChannel','请先运行信道仿真。');
        [reply,message]=m03.publish_channel06(state.channelMeta,sid06.Value,receiverOptions);
        m03.write_json(fullfile(session,'receiver06_last_channel_status.json'),message);
        receiverStatus.Value=splitlines(jsonencode(reply,PrettyPrint=true));
        appendLog('已向06提交标注为软件仿真的信道参数。');
    end
    function stopAll(~,~)
        state.cancel=true;
        if ~isempty(state.player), stop(state.player); end
        appendLog('已请求停止当前输出/UDP操作。');
    end
    function closeApp(~,~)
        state.cancel=true;
        if ~isempty(state.player), stop(state.player); end
        delete(fig);
    end
end
function values=parseNumbers(text)
parts=regexp(strtrim(char(text)),'[,;\s]+','split'); values=str2double(parts);
assert(~isempty(values) && all(isfinite(values)),'m03:Numbers','请输入空格分隔的有限数值。');
end
