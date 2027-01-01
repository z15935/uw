function fig = start_air
% 双机空气通信，先在 A 备好波形，再在 B 开始录音，最后 A 发送。
root = studio_setup;
devices = audiodevinfo;
wave = [];
player = [];
last = [];
details = {};
busy = false;
fig = uifigure('Name','听澜  |  双机空气通信','Position',[80 80 940 635], ...
    'CloseRequestFcn',@closeWindow);
grid = uigridlayout(fig,[9 2],'RowHeight',{38,32,32,34,38,36,'1x',105,36}, ...
    'Padding',[18 16 18 16],'BackgroundColor',[.94 .97 .98]);
heading = uilabel(grid,'Text','双机空气通信     /     4 秒录音 · 17.38 秒传输', ...
    'FontSize',20,'FontWeight','bold','FontColor',[.03 .31 .36]);
heading.Layout.Column = [1 2];
mic = deviceList(devices.input,'输入');
speaker = deviceList(devices.output,'输出');
uilabel(grid,'Text','A 端   录好语音，等待 B 端开始接收','FontWeight','bold');
uilabel(grid,'Text','B 端   先打开接收台，再开始接收','FontWeight','bold');
processing = uidropdown(grid,'Items',{'原声 + VAD','谱减 + VAD','神经网络 + VAD'}, ...
    'ItemsData',{'original','spectral','neural'});
right = uigridlayout(grid,[1 2],'Padding',[0 0 0 0]);
uibutton(right,'Text','打开 06 接收台','ButtonPushedFcn',@openPanel);
push = uicheckbox(right,'Text','回传本机 06','Value',true);
left = uigridlayout(grid,[1 2],'Padding',[0 0 0 0]);
uibutton(left,'Text','A  录音 4 秒','ButtonPushedFcn',@(~,~) prepare(false));
uibutton(left,'Text','使用内置测试句','ButtonPushedFcn',@(~,~) prepare(true));
rxButton = uibutton(grid,'Text','B  开始接收 25 秒，结束后自动播放','ButtonPushedFcn',@receive);
txButton = uibutton(grid,'Text','A  外放发送','Enable','off','ButtonPushedFcn',@transmit);
for button=[rxButton txButton]
    button.BackgroundColor = [.02 .36 .41];
    button.FontColor = 'white';
    button.FontWeight = 'bold';
end
tools = uigridlayout(grid,[1 3],'Padding',[0 0 0 0]);
uibutton(tools,'Text','重新播放','ButtonPushedFcn',@replay);
uibutton(tools,'Text','停止外放','ButtonPushedFcn',@stopAudio);
uibutton(tools,'Text','本次识别详情','ButtonPushedFcn',@showDetails);
ax = uiaxes(grid);
ax.Layout.Column=[1 2];
title(ax,'等待发送或接收');
logBox = uitextarea(grid,'Editable','off','Value',{'两台电脑使用相同版本。先在 A 准备语音，再点 B 接收，看到正在录音后 5 秒内点 A 外放。'});
logBox.Layout.Column=[1 2];
bottom = uigridlayout(grid,[1 3],'Padding',[0 0 0 0]);
bottom.Layout.Column=[1 2];
uibutton(bottom,'Text','导入接收 WAV 复测','ButtonPushedFcn',@importRx);
uibutton(bottom,'Text','声纹库与账号','ButtonPushedFcn',@(~,~) speaker_demo());
uibutton(bottom,'Text','打开记录目录','ButtonPushedFcn',@openFolder);
    function list=deviceList(items,label)
        names = [{[label ' · 系统默认设备']},{items.Name}];
        list = uidropdown(grid,'Items',names,'ItemsData',[-1 [items.ID]]);
    end
    function notify(message)
        logBox.Value = string(message);
        drawnow;
    end
    function finish()
        busy=false;
    end
    function x=capture(seconds)
        stopAudio();
        if mic.Value==-1
            recorder = audiorecorder(48000,16,1);
        else
            recorder = audiorecorder(48000,16,1,mic.Value);
        end
        recordblocking(recorder,seconds);
        x = getaudiodata(recorder);
        assert(numel(x)>=48000*(seconds-0.1),'录音中断，请检查所选输入。');
    end
    function playSignal(x)
        stopAudio();
        if speaker.Value==-1
            player = audioplayer(x,48000,16);
        else
            player = audioplayer(x,48000,16,speaker.Value);
        end
        play(player);
    end
    function prepare(example)
        if busy, return; end
        busy=true;
        cleanup = onCleanup(@finish);
        txButton.Enable='off';
        wave=[];
        try
            if example
                [x,fs] = audioread(fullfile(root,'UW05','data','speech','input_8k.wav'));
            else
                notify('A 正在录音，开头安静半秒，再说一句短话。');
                x=capture(4);
                fs=48000;
            end
            notify('A 正在处理和编码，请等到准备完成再启动 B。');
            [wave,~,folder] = air_tx(x,fs,processing.Value);
            plot(ax,(0:numel(wave)-1)/48000,wave);
            title(ax,'A 端待发送波形  /  秒');
            txButton.Enable='on';
            notify(["A 已准备好。先让 B 开始接收，再点外放发送。";string(folder)]);
        catch err
            notify(err.message);
        end
    end
    function transmit(~,~)
        if busy || isempty(wave), return; end
        busy=true;
        cleanup=onCleanup(@finish);
        try
            playSignal(wave);
            notify('A 正在外放数字调制信号，请保持设备位置固定。');
            while isplaying(player), pause(.1); end
            if player.CurrentSample<numel(wave)-2 && player.CurrentSample>1
                notify('A 外放已停止。');
            else
                notify('A 外放结束，等待 B 解码。');
            end
        catch err
            notify(err.message);
        end
    end
    function receive(~,~)
        if busy, return; end
        busy=true;
        cleanup=onCleanup(@finish);
        try
            notify('B 正在接收 25 秒，请立即点击 A 外放发送。');
            x=capture(25);
            decode(x,48000);
        catch err
            notify(err.message);
        end
    end
    function importRx(~,~)
        if busy, return; end
        [file,path]=uigetfile('*.wav','选择 B 端原始录音');
        if isequal(file,0), return; end
        busy=true;
        cleanup=onCleanup(@finish);
        try
            [x,fs]=audioread(fullfile(path,file));
            decode(x(:,1),fs);
        catch err
            notify(err.message);
        end
    end
    function decode(x,fs)
        details={};
        last=[];
        notify('B 正在同步、纠错和校验。');
        last=air_rx(x,fs);
        text=sprintf('B 端   CRC %d / 40    丢帧 %d    相关峰 %.3f    近满量程 %d 点', ...
            last.stats.unique_ok,last.stats.lost,last.peak,last.clipped);
        if last.stats.unique_ok==0
            plot(ax,(0:numel(x)-1)/fs,x);
            title(ax,'未解出有效帧  /  原始录音');
            notify([string(text);"检查设备、距离、系统语音增强及发送时机。"]);
            return
        end
        [voice,rate]=audioread(last.wav);
        plot(ax,(0:numel(voice)-1)/rate,voice);
        title(ax,'B 端恢复语音  /  秒');
        message=string(text);
        try
            playVoice(voice,rate);
        catch err
            message(end+1,1)="扬声器播放失败，录音已保存。"+string(err.message);
        end
        notify([message;"正在本地转写及匹配声纹。"]);
        try
            [logFile,lines,details]=team_receive(last.folder,last.sid,false,'air');
            if isempty(lines), lines="没有可用定稿，请试听恢复语音。"; end
            notify([message;lines;last.folder]);
            if push.Value
                send_air_log(logFile);
                web(char("http://127.0.0.1:18606/?sid="+last.sid),'-browser');
            end
        catch err
            notify([string(logBox.Value(:));"本机面板或转写未完成："+string(err.message)]);
        end
    end
    function showDetails(~,~)
        if ~isempty(details), show_identity(details,last.sid); end
    end
    function replay(~,~)
        if ~busy && ~isempty(last) && last.stats.unique_ok>0
            [x,fs]=audioread(last.wav);
            playVoice(x,fs);
        end
    end
    function playVoice(x,fs)
        y=uw02src.resample_audio(x,fs,48000);
        playSignal(y/max(1,max(abs(y))));
    end
    function stopAudio(varargin)
        if ~isempty(player), stop(player); end
    end
    function openPanel(~,~)
        winopen(fullfile(root,'UW06','启动接收端.bat'));
    end
    function openFolder(~,~)
        folder=fullfile(root,'air_runs');
        if ~isfolder(folder), mkdir(folder); end
        winopen(folder);
    end
    function closeWindow(~,~)
        if busy, stopAudio(); return; end
        stopAudio();
        delete(fig);
    end
end
