function T = compare02(out)
% 使用 run02 保存的同一段语音，实带通信号加白噪声；已知帧到达时间。
base=fileparts(mfilename('fullpath'));
if nargin<1, out=fullfile(base,'sessions','original'); end
modes={'BPSK','QPSK'};
snrs=-6:2:8;
R=3; % 每个信噪比完整重放三次
rs=RandStream('mt19937ar','Seed',20261231);
C=cell(2,1);
rows=cell(0,10);
for m=1:2
    mode=modes{m};
    s=load(fullfile(out,[mode '_speech.mat']));
    ref=load(fullfile(out,'reference',[mode '_bits.mat']));
    s.frameStart=ref.frameStart; s.frameLength=ref.frameLength;
    s.seq=ref.frameIds; s.payloadBits=ref.knownBits;
    c=s.cfg;
    bw=band99(s.txWave,c.FsWave);
    H=numel(c.preambleBits)+c.headBits;
    N=numel(s.seq);
    for db=snrs
        errors=0; total=0; received=0; delivered=0;
        for trial=1:R
            for k=1:N
                ix=s.frameStart(k)+(0:s.frameLength(k)-1);
                x=s.txWave(ix);
                assert(abs(mean(x.^2)-c.frameRms^2)<1e-8);
                y=x+c.frameRms*10^(-db/20)*randn(rs,size(x));
                [f,z]=uw_rx(y,c);
                b=s.payloadBits{k};
                % BER 单独使用发送端已知边界，避免只统计 CRC 通过的帧。
                w=z(H+(1:numel(b)/m));
                if m==1
                    hard=real(w)<0;
                else
                    hard=reshape([real(w)<0,imag(w)<0].',[],1);
                end
                errors=errors+nnz(hard~=b);
                total=total+numel(b);
                if f.ok && f.seq==s.seq(k) && strcmp(f.mode,mode) && numel(f.payloadBits)==numel(b)
                    received=received+1;
                    delivered=delivered+numel(b);
                end
                if db==4 && trial==1 && numel(C{m})<2400
                    C{m}=[C{m};w]; %#ok<AGROW>
                end
            end
        end
        rows(end+1,:)={mode,db,bw,total,errors,errors/total,R*N,received,...
            1-received/(R*N),delivered*c.FsWave/(R*numel(s.txWave))}; %#ok<AGROW>
    end
end
T=cell2table(rows,'VariableNames',{'Mode','SNR_dB','BW99_Hz','PayloadBits','BitErrors',...
    'BER','Sent','CRCpass','FrameLoss','Goodput_bps'});
writetable(T,fullfile(out,'performance.csv'));
disp(T)
drawFigures(T,C,out)
end

function bw=band99(x,fs)
% 正频率累积能量 0.5% 至 99.5% 分位之差
N=numel(x);
p=abs(fft(x)).^2;
e=cumsum(p(1:floor(N/2)+1)); e=e/e(end);
bw=fs/N*(find(e>=0.995,1)-find(e>=0.005,1));
end

function drawFigures(T,C,out)
colors=[0.02 0.36 0.58;0.80 0.29 0.09];
modes={'BPSK','QPSK'};
F=figure('Visible','off','Color','w','Position',[20 20 1040 450]);
tl=tiledlayout(F,1,2,'Padding','compact','TileSpacing','compact');
for m=1:2
    ax=nexttile(tl);
    scatter(ax,real(C{m}),imag(C{m}),7,colors(m,:),'filled','MarkerFaceAlpha',.3);
    hold(ax,'on')
    if m==1, refs=[1 -1]; else, refs=[1+1i 1-1i -1+1i -1-1i]/sqrt(2); end
    plot(ax,real(refs),imag(refs),'kx','LineWidth',2,'MarkerSize',10)
    axis(ax,'equal'); axis(ax,[-1.9 1.9 -1.9 1.9]); grid(ax,'on')
    xlabel(ax,'I'); ylabel(ax,'Q'); title(ax,modes{m});
    ax.FontSize=11;
end
title(tl,'载荷星座图  |  实带通白噪声信道，采样点信噪比 4 dB，黑叉为理想符号','FontName','Microsoft YaHei','FontSize',14);
exportgraphics(F,fullfile(out,'constellations.png'),'Resolution',160);
close(F);
F=figure('Visible','off','Color','w','Position',[20 20 1180 410]);
tl=tiledlayout(F,1,3,'Padding','compact','TileSpacing','compact');
labels={'载荷误码率 (%)','丢帧率 (%)','有效载荷速率 (kbit/s)'};
marks={'-o','-s'};
for i=1:3
    ax=nexttile(tl); hold(ax,'on')
    for m=1:2
        A=T(strcmp(T.Mode,modes{m}),:);
        V=[A.BER*100 A.FrameLoss*100 A.Goodput_bps/1000];
        plot(ax,A.SNR_dB,V(:,i),marks{m},'Color',colors(m,:),'LineWidth',1.8,'MarkerSize',6);
    end
    grid(ax,'on'); ax.FontSize=11; ax.XTick=-6:2:8;
    xlabel(ax,'SNR (dB)'); title(ax,labels{i},'FontName','Microsoft YaHei');
    if i==1, legend(ax,modes,'Location','northeast','Box','off'); end
end
title(tl,'同一语音的双模式仿真  |  已知帧首，等帧内均方功率，横轴为实波形采样点信噪比','FontName','Microsoft YaHei','FontSize',14);
exportgraphics(F,fullfile(out,'performance.png'),'Resolution',155);
close(F);
end
