function fig = start_team
% 听澜统一工作台。所有处理都使用当前选择的同一份录音。
root = studio_setup;
source = fullfile(root,'UW05','data','speech','input_8k.wav');
active = [];
player = [];
manager = [];
fig = uifigure('Name','听澜  |  水声通信实验室','Position',[60 50 1100 710]);
main = uigridlayout(fig,[3 2],'RowHeight',{46,'1x',34},'ColumnWidth',{265,'1x'}, ...
    'BackgroundColor',[.94 .96 .97],'Padding',[16 12 16 12]);
titleLabel = uilabel(main,'Text','听澜   /   水声通信实验室','FontSize',23,'FontWeight','bold','FontColor',[.04 .26 .32]);
titleLabel.Layout.Column = [1 2];
left = uigridlayout(main,[16 1],'RowHeight',{26,29,29,29,26,29,29,29,38,25,29,29,29,29,29,32},'RowSpacing',4);
uilabel(left,'Text','发送端输入','FontWeight','bold');
fileLabel = uilabel(left,'Text','内置合成语音  ·  4.56 秒');
uibutton(left,'Text','导入语音或音乐','ButtonPushedFcn',@choose);
uibutton(left,'Text','麦克风录制 8 秒','ButtonPushedFcn',@record);
uilabel(left,'Text','通信设置','FontWeight','bold');
process = uidropdown(left,'Items',{'原声 + VAD','谱减 + VAD','神经网络 + VAD','音乐直通与识曲'},'ItemsData',{'original','spectral','neural','music'});
mode = uidropdown(left,'Items',{'QPSK','BPSK'});
channel = uidropdown(left,'Items',{'单径加噪','直连','三径干扰','自定义信道'}, ...
    'ItemsData',{'single','direct','multi','custom'});
uibutton(left,'Text','运行本次通信','FontWeight','bold','BackgroundColor',[.03 .38 .43], ...
    'FontColor','white','ButtonPushedFcn',@run);
push = uicheckbox(left,'Text','同步发送至本机接收台');
uibutton(left,'Text','打开 06 接收台与问答','ButtonPushedFcn',@openServer);
uibutton(left,'Text','声纹注册与账号管理','ButtonPushedFcn',@manage);
uibutton(left,'Text','批量建库、校准与盲测','ButtonPushedFcn',@build);
uibutton(left,'Text','导入授权曲库','ButtonPushedFcn',@music);
uibutton(left,'Text','设备、扫频与 UDP 工具','ButtonPushedFcn',@(~,~) run_member03());
uibutton(left,'Text','通信机文件收发','ButtonPushedFcn',@hardware);
right = uigridlayout(main,[6 1],'RowHeight',{36,'1x','1x','1x',90,36});
summary = uilabel(right,'Text','准备就绪','FontWeight','bold','FontSize',15);
a = uiaxes(right); title(a,'输入语音');
b = uiaxes(right); title(b,'前导相关峰');
c = uiaxes(right); title(c,'接收端恢复音频');
lines = uitextarea(right,'Editable','off','Value',{'识别结果与字幕将在本次通信完成后显示。'});
actions = uigridlayout(right,[1 6],'Padding',[0 0 0 0],'ColumnSpacing',5);
uibutton(actions,'Text','试听输入','ButtonPushedFcn',@(~,~) listen(source));
uibutton(actions,'Text','试听恢复','ButtonPushedFcn',@replay);
uibutton(actions,'Text','停止播放','ButtonPushedFcn',@stopAudio);
currentButton = uibutton(actions,'Text','本次识别详情','Enable','off','ButtonPushedFcn',@currentReport);
uibutton(actions,'Text','历史测试报告','ButtonPushedFcn',@voiceReport);
uibutton(actions,'Text','打开会话目录','ButtonPushedFcn',@openFolder);
status = uilabel(main,'Text','当前为本机仿真。水池实验请按附录操作。');
status.Layout.Column = [1 2];
preview();
bankStatus();

    function info(msg)
        status.Text = char(msg);
        drawnow;
    end
    function bankStatus()
        file = fullfile(root,'UW04','speaker_templates.mat');
        n = 0;
        if isfile(file)
            data = load(file,'users');
            n = numel(data.users);
        end
        rule = voice_rule(voice_threshold);
        info(sprintf('本机仿真    |    声纹库 %d 人    |    高阈值 %.4f    低阈值 %.4f',n,rule.high,rule.low));
    end
    function preview()
        y = studio_read(source,16000);
        plot(a,(0:numel(y)-1)/16000,y,'Color',[.08 .37 .50]);
        title(a,'原始输入  /  秒');
        active = [];
        currentButton.Enable = 'off';
        cla(b); cla(c);
        summary.Text = '等待运行';
        lines.Value = {''};
    end
    function hardware(~,~)
        try
            modem_panel(source,mode.Value,process.Value,push.Value);
        catch e
            uialert(fig,e.message,'通信机文件处理失败');
        end
    end
    function choose(~,~)
        [name,path] = uigetfile('*.wav;*.m4a;*.mp3;*.flac');
        if isequal(name,0), return; end
        source = fullfile(path,name);
        fileLabel.Text = name;
        preview();
    end
    function record(~,~)
        info('正在录音，开头请安静半秒，录制 8 秒。');
        try
            rec = audiorecorder(16000,16,1);
            recordblocking(rec,8);
            folder = fullfile(root,'private');
            if ~isfolder(folder), mkdir(folder); end
            source = [tempname(folder) '.wav'];
            audiowrite(source,getaudiodata(rec),16000);
            fileLabel.Text = '麦克风录音';
            preview();
            bankStatus();
        catch err
            info(err.message);
        end
    end
    function run(~,~)
        params = struct();
        if strcmp(channel.Value,'custom')
            v = inputdlg({'输入信噪比 dB','衰减 dB','延迟 ms，空格分隔','增益，空格分隔','随机种子'}, ...
                '自定义信道',1,{'25','2','0 0.5','1 0.3','4'});
            if isempty(v), return; end
            params = struct('snrDb',str2double(v{1}),'attenuationDb',str2double(v{2}), ...
                'delaysMs',sscanf(v{3},'%f'),'gains',sscanf(v{4},'%f'),'seed',str2double(v{5}));
        end
        controls = left.Children;
        set(controls,'Enable','off');
        cleanup = onCleanup(@() set(controls,'Enable','on'));
        active = [];
        currentButton.Enable = 'off';
        cla(b); cla(c);
        lines.Value = {''};
        summary.Text = '处理中';
        try
            active = studio_run(source,mode.Value,channel.Value,process.Value,push.Value,params,@info);
            T = active.summary;
            summary.Text = sprintf('%s    检出 %d    CRC %d / %d    有效速率 %.0f bit/s    讲话帧 %d', ...
                T.mode,T.detected,T.crcOK,T.expected,T.payloadBps,active.vad);
            S = load(active.stem+"_correlation.mat");
            plot(b,(0:numel(S.score)-1)/S.fs,S.score);
            hold(b,'on');
            plot(b,(S.starts-1)/S.fs,S.score(S.starts),'ro');
            hold(b,'off');
            title(b,'接收相关峰  /  秒');
            inputs = load(fullfile(active.folder,'part01_frames.mat'),'result');
            signal = inputs.result;
            t = (0:numel(signal.raw)-1)/signal.sampleRate;
            plot(a,t,signal.raw,'Color',[.65 .75 .8]);
            hold(a,'on');
            plot(a,t,signal.processed,'Color',[.03 .35 .45]);
            stairs(a,signal.frames.timestampSec,0.8*double(signal.frames.vad),'Color',[.78 .38 .16]);
            hold(a,'off');
            title(a,'灰色原声   /   蓝色处理结果   /   橙色讲话标记');
            [y,rate] = audioread(active.wav);
            plot(c,(0:numel(y)-1)/rate,y,'Color',[.01 .46 .41]);
            title(c,'恢复音频  /  秒');
            lines.Value = active.lines;
            if ~isempty(active.details)
                currentButton.Enable = 'on';
            end
            info(active.sid+"    "+active.folder);
            if active.sent
                web(char("http://127.0.0.1:18606/?sid="+active.sid),'-browser');
            end
        catch err
            summary.Text = '本次处理未完成';
            lines.Value = {err.message};
            info('请检查输入或本机接收服务。');
        end
    end
    function openServer(~,~)
        winopen(fullfile(root,'UW06','启动接收端.bat'));
    end
    function manage(~,~)
        if isempty(manager) || ~isvalid(manager)
            manager = speaker_demo;
        else
            figure(manager);
        end
    end
    function build(~,~)
        folder = uigetdir(fileparts(root),'选择每人 01 至 10 号录音所在目录');
        if isequal(folder,0), return; end
        if ~isempty(manager) && isvalid(manager), delete(manager); end
        try
            info('正在提取声纹、校准并评估。旧库会在本机备份。');
            r = build_voices(folder);
            lines.Value = {sprintf('注册 %d 人，留出测试 %d 段，正确 %d 段，拒识 %d 段。',r.members,r.total,r.correct,r.unknown)};
            bankStatus();
        catch err
            info(err.message);
        end
    end
    function currentReport(~,~)
        if ~isempty(active) && ~isempty(active.details)
            show_identity(active.details,active.sid);
        end
    end
    function voiceReport(~,~)
        reports = dir(fullfile(root,'private','*','confusion.csv'));
        if isempty(reports), info('请先完成批量建库。'); return; end
        show_history(reports);
    end
    function music(~,~)
        folder = uigetdir;
        if isequal(folder,0), return; end
        target = fullfile(root,'private');
        if ~isfolder(target), mkdir(target); end
        db = m03.build_library(folder,fullfile(target,'music.mat'));
        info(sprintf('已建立 %d 首歌曲的本地指纹库。',numel(db.tracks)));
    end
    function listen(file)
        stopAudio();
        [y,fs] = audioread(file);
        player = audioplayer(y,fs);
        play(player);
    end
    function stopAudio(varargin)
        if ~isempty(player), stop(player); end
    end
    function replay(~,~)
        if ~isempty(active), listen(active.wav); end
    end
    function openFolder(~,~)
        if ~isempty(active), winopen(char(active.folder)); end
    end
end
