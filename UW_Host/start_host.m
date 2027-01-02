function fig=start_host
root=fileparts(mfilename('fullpath'));
work=fullfile(root,'sessions'); if ~isfolder(work),mkdir(work);end
[x,fs]=audioread(fullfile(root,'input_8k.wav')); x=x(1:4*fs);
tx={}; rx={}; stream=uint8([]); io=[]; timerObj=[]; rxdir=''; y=[]; last=[]; serialLog='';
names={'Codec 2  ·  700 bit/s','团队 ADPCM  ·  16 kbit/s'};
fig=uifigure('Name','听澜  /  通信机上位机','Position',[80 80 1080 698],'CloseRequestFcn',@shutdown);
g=uigridlayout(fig,[3 2],'RowHeight',{44,'1x',135},'ColumnWidth',{355,'1x'},'BackgroundColor',[.93 .96 .97]);
title1=uilabel(g,'Text','听澜   /   短语音收发','FontSize',23,'FontWeight','bold','FontColor',[.03 .29 .34]);
state=uilabel(g,'Text','离线   ·   默认 4 秒合成样例','FontSize',16);
a=uigridlayout(g,[12 2],'RowHeight',{27,34,34,34,34,34,27,34,34,34,34,34},'RowSpacing',6);
wide(uilabel(a,'Text','01   采集与压缩','FontWeight','bold'));
button(a,'导入音频',@importAudio); button(a,'麦克风录 4 秒',@record);
front=uidropdown(a,'Items',{'原声 + VAD','谱减 + VAD','神经降噪 + VAD'},'ItemsData',{'original','spectral','neural'});
button(a,'试听输入',@()sound(x,fs));
codec=uidropdown(a,'Items',names,'ItemsData',[1 2]); limit=uieditfield(a,'numeric','Limits',[32 500],'Value',480,'RoundFractionalValues','on','Tooltip','含协议头的单包上限，字节');
button(a,'压缩并保存分包',@prepare); button(a,'本地回放验证',@local);
button(a,'导入分包目录',@loadparts); button(a,'打开记录目录',@()winopen(work));
wide(uilabel(a,'Text','02   数据接口    /    默认为本机回环','FontWeight','bold'));
kind=uidropdown(a,'Items',{'UDP','串口 8N1'});
button(a,'打开 / 关闭接口',@connect);
peer=uieditfield(a,'text','Value','127.0.0.1','Tooltip','目标 IPv4 地址，串口填 COM 号');
target=uieditfield(a,'numeric','Value',21040,'Limits',[1 4000000],'RoundFractionalValues','on','Tooltip','目标端口，串口填波特率');
uilabel(a,'Text','本地 UDP 监听端口'); port=uieditfield(a,'numeric','Limits',[1 65535],'Value',21040,'RoundFractionalValues','on');
uilabel(a,'Text','待发送包序号'); seq=uieditfield(a,'numeric','Value',1,'Limits',[1 Inf],'RoundFractionalValues','on');
button(a,'发送所选包',@send); button(a,'重置接收',@reset);
b=uigridlayout(g,[6 2],'RowHeight',{26,'1x',26,'1x',34,34});
info=uilabel(b,'Text','发射端    /    请先压缩分包','FontWeight','bold'); wide(info);
ax=uiaxes(b); wide(ax); plotAudio(ax,x,fs);
result=uilabel(b,'Text','接收端    /    等待数据','FontWeight','bold'); wide(result);
ay=uiaxes(b); wide(ay);
button(b,'播放恢复语音',@play);button(b,'导出恢复 WAV',@exportAudio);
button(b,'声纹与字幕（需 Studio）',@()analyze(false));button(b,'分析并推送至 06',@()analyze(true));
log=uitextarea(g,'Editable','off','Value',{'UV1 应用协议  |  请先做本地回放。设备端须支持二进制透传或另配适配器。'});wide(log);
for h={front,codec,limit},h{1}.ValueChangedFcn=@(~,~)invalidate();end
    function wide(h)
        h.Layout.Column=[1 2];
    end
    function button(parent,label,fn)
        uibutton(parent,'Text',label,'ButtonPushedFcn',@(~,~)safe(fn));
    end
    function safe(fn)
        try, fn(); catch e, note(e.message); uialert(fig,e.message,'处理失败'); end
    end
    function note(s)
        s=string(s);
        entries=[string(datetime('now','Format','HH:mm:ss'))+"  "+s(:);string(log.Value(:))];
        log.Value=entries(1:min(80,end));
    end
    function plotAudio(axis,z,rate)
        plot(axis,(0:numel(z)-1)/rate,z,'Color',[.02 .43 .49]);
        axis.XLim=[0 numel(z)/rate]; axis.YLim=[-1 1]; grid(axis,'on');
    end
    function invalidate()
        tx={}; info.Text='参数已变更，请重新压缩'; seq.Value=1;
    end
    function importAudio()
        [n,d]=uigetfile('*.wav;*.flac;*.m4a;*.mp3'); if isequal(n,0),return;end
        [v,s]=audioread(fullfile(d,n)); assert(size(v,1)/s<=60 && size(v,1)/s>=0.2,'请选择 0.2 到 60 秒音频');
        x=mean(v,2);fs=s; invalidate(); plotAudio(ax,x,fs); note(n);
    end
    function record()
        note('开始录音，前半秒保持安静');drawnow
        rec=audiorecorder(16000,16,1);recordblocking(rec,4);
        x=getaudiodata(rec); fs=16000; invalidate();plotAudio(ax,x,fs); note('录音完成');
    end
    function d=newdir(tag)
        d=fullfile(work,[tag char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))]); mkdir(d);
    end
    function prepare()
        invalidate(); d=newdir('TX_'); note('处理中…');drawnow
        v=host_resample(x,fs,16000); v=v/max(1,max(abs(v)));
        t=host_front(numel(v)/16000,d,front.Value,v);
        q=host_resample(t.processed,16000,8000);q=q/max(1,max(abs(q)));
        assert(numel(q)<=480000 && norm(q)>0,'无有效输入或超过 60 秒');
        bytes=host_codec("encode",q,[],codec.Value);
        packets=host_packet('pack',bytes,numel(q),limit.Value,codec.Value);
        for j=1:numel(packets),storebin(fullfile(d,sprintf('%05d.bin',j)),packets{j},'wb');end
        tx=packets; info.Text=sprintf('%s   /   %d 字节   /   %d 包',names{codec.Value},numel(bytes),numel(tx));
        note([string(info.Text);string(d)]);
    end
    function storebin(f,v,op)
        h=fopen(f,op); assert(h>=0); c=onCleanup(@()fclose(h));assert(fwrite(h,v,'uint8')==numel(v));
    end
    function local()
        assert(~isempty(tx),'请先压缩'); reset(); rx=tx; decode('本地回放');
    end
    function reset()
        rx={}; y=[];rxdir='';stream=uint8([]);cla(ay); result.Text='接收已重置';
    end
    function loadparts()
        d=uigetdir(work); if isequal(d,0),return;end
        files=dir(fullfile(d,'*.bin')); assert(~isempty(files),'没有分包');
        reset();
        for j=1:numel(files)
            assert(files(j).bytes<=500,'文件过大');
            h=fopen(fullfile(d,files(j).name),'rb');assert(h>=0);
            rx{j}=fread(h,inf,'*uint8');fclose(h);
        end
        decode('文件导入');
    end
    function decode(tag)
        r=host_packet('join',rx);
        if ~isempty(r.missing)
            result.Text=sprintf('%s   %d / %d 包',r.sid,r.N-numel(r.missing),r.N);
            note("待补包 "+mat2str(r.missing(1:min(end,20))));return
        end
        y=r.audio; rxdir=newdir('RX_'); mode=names{r.codec}; count=r.N;
        audiowrite(fullfile(rxdir,'recovered.wav'),y,8000);
        save(fullfile(rxdir,'receipt.mat'),'mode','count','tag');
        result.Text=sprintf('%s   %s   %s   %.2f 秒',tag,r.sid,mode,numel(y)/8000);
        plotAudio(ay,y,8000);note([string(result.Text);string(rxdir)]);
        if r.codec==1,note('700C 低码率模式。已有声纹库留出测试 0/30，身份需人工复核。');end
    end
    function play()
        assert(~isempty(y),'尚无完整语音');sound(y,8000);
    end
    function exportAudio()
        assert(~isempty(y),'尚无完整语音'); [n,d]=uiputfile('*.wav');if ~isequal(n,0),audiowrite(fullfile(d,n),y,8000);end
    end
    function analyze(push)
        assert(~isempty(y),'尚无完整语音');
        studio=fullfile(fileparts(root),'UW_Studio','UW_Studio');
        if ~isfile(fullfile(studio,'team_asr.py')),studio=uigetdir(fileparts(root),'选择内层 UW_Studio');end
        if isequal(studio,0),return;end
        sid="HOST_"+string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
        [~,lines]=host_analyze(rxdir,sid,push,studio);
        note([sid;lines]);
    end
    function connect()
        if ~isempty(io),disconnect();return;end
        if strcmp(kind.Value,'UDP')
            assert(target.Value<=65535,'请检查目标端口');
            bind='0.0.0.0'; if strcmp(peer.Value,'127.0.0.1'),bind='127.0.0.1';end
            io=udpport("datagram","IPV4","LocalHost",bind,"LocalPort",port.Value);
        else
            io=serialport(peer.Value,target.Value); serialLog=fullfile(newdir('COM_'),'raw.dat');
        end
        for obj={kind,peer,target,port},obj{1}.Enable='off';end
        timerObj=timer('ExecutionMode','fixedSpacing','Period',.15,'TimerFcn',@poll);
        start(timerObj);state.Text=sprintf('%s 已打开    /    %s    %d',kind.Value,peer.Value,target.Value);
    end
    function disconnect()
        if ~isempty(timerObj),stop(timerObj); delete(timerObj);timerObj=[];end
        io=[]; stream=uint8([]);state.Text='接口已关闭';
        for obj={kind,peer,target,port},obj{1}.Enable='on';end
    end
    function send()
        assert(~isempty(io) && seq.Value<=numel(tx),'需打开接口并选择有效包序号');
        loop=strcmp(kind.Value,'UDP') && strcmp(peer.Value,'127.0.0.1');
        if ~loop
            assert(isempty(last) || toc(last)>=30,'外部接口发送间隔至少 30 秒');
            answ=uiconfirm(fig,'仅用于已确认可接收 UV1 的透传接口。确认本次发送？','外部接口','Options',{'发送','取消'},'DefaultOption',2,'CancelOption',2);
            if ~strcmp(answ,'发送'),return;end
        end
        j=seq.Value;
        if strcmp(kind.Value,'UDP'),write(io,tx{j}(:)','uint8',peer.Value,target.Value);
        else,write(io,tx{j},'uint8');end
        if ~loop,last=tic;end
        note(sprintf('已交给本机接口 %d/%d，未确认对端收到',j,numel(tx)));seq.Value=min(j+1,numel(tx));
    end
    function poll(~,~)
        try
            packets={};
            if strcmp(kind.Value,'UDP')
                n=min(50,io.NumDatagramsAvailable);
                if n==0,return;end
                rows=read(io,n,'uint8');
                for j=1:n,packets{j}=uint8(rows(j).Data(:));end
            else
                n=min(4096,io.NumBytesAvailable);if n==0,return;end
                raw=uint8(read(io,n,'uint8'));storebin(serialLog,raw,'ab');
                [packets,stream]=host_stream([stream;raw(:)]);
                state.Text=sprintf('串口记录中   /   本次 %d 字节',n);
            end
            for j=1:numel(packets)
                try
                    p=packets{j}; a1=host_packet('parse',p);
                    if ~isempty(rx)
                        a0=host_packet('parse',rx{1});
                        if ~strcmp(a0.sid,a1.sid)
                            if isempty(y),note('另一个会话已忽略，请先重置接收');continue;end
                            reset();
                        elseif ~isempty(y),continue
                        end
                    end
                    if ~isempty(rx) && any(cellfun(@(v)isequal(p,v),rx)),continue;end
                    rx{end+1}=p;decode(kind.Value);
                catch e,note(e.message);end
            end
        catch e,note(e.message);disconnect();end
    end
    function shutdown(~,~)
        disconnect();delete(fig);
    end
end
