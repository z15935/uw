function compare05
% 为 02 提供补充的等功率 AWGN 联调数据。使用 256 bit 已知正确帧。
% 帧首理想已知。FER 按实际接收机计；原始载荷 BER 按已知格式强制切片。
root=fileparts(mfilename('fullpath')); rng(202605,'twister');
P=load(fullfile(root,'data','share04','preamble.mat')); h=P.cfg.rrc(:);
names={'BPSK','QPSK'}; trials=100; k=0;
for m=0:1
    mode=names{m+1};
    A=load(fullfile(root,'data','share04',[mode '_good.mat']));
    w=A.txWave(:);w=.16*w/sqrt(mean(w.^2));
    carrier=2*exp(-2i*pi*P.fc*(0:numel(w)-1)'/P.FsWave);
    for snr_dB=-12:3:6
        count=0; errors=0;
        for j=1:trials
            r=w+.16*10^(-snr_dB/20)*randn(size(w));
            D=uw05_rx(r,P.FsWave,1,0);
            count=count+(D.crc && D.mode==m && D.seq==0 && isequal(D.payload,A.payloadBits(:)));
            z=conv(r.*carrier,h);
            z=z(numel(h):P.sps:numel(r));
            z=z/mean(z(1:63).*(1-2*double(P.preambleBits(:))));
            body=z(104:end);
            if m==0,bits=real(body)<0;
            else,bits=reshape([real(body)<0,imag(body)<0].',[],1);end
            errors=errors+nnz(bits(1:256)~=A.payloadBits(:));
        end
        k=k+1;
        rows(k)=struct('mode',mode,'snr_dB',snr_dB,'trials',trials,...
            'passed',count,'bit_errors',errors,'payload_BER',errors/(256*trials),...
            'frame_error_rate',1-count/trials,...
            'goodput_bps',count/trials*256*P.FsWave/(numel(w)+P.cfg.guard)); %#ok<AGROW>
    end
end
T=struct2table(rows);writetable(T,fullfile(root,'results','awgn.csv'));disp(T)
end
