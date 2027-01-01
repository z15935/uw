function verify05
% 回归测试。参考 CSV 与原始语音仅用于解调结束后的离线验证。
run05;
root=fileparts(mfilename('fullpath')); out=fullfile(root,'results');
known=fullfile(root,'data','share04'); speech=fullfile(root,'data','speech');
ref=readtable(fullfile(speech,'reference','frame_starts.csv'));
[x,fs]=audioread(fullfile(speech,'input_8k.wav'));assert(fs==8000);
[a,fa]=audioread(fullfile(speech,'demo.wav'));
y=resample(a,8000,fa);assert(max(abs(y-x))<=2^-23);
expected=encode_check(y);
assert(uw05_crc(reshape((dec2bin(double('123456789'),8)-'0').',[],1))==hex2dec('29B1'));
for m=0:1
    names={'BPSK','QPSK'}; name=names{m+1};
    for kind={'good','bad'}
        stem=fullfile(known,[name '_' kind{1}]);
        K=load([stem '.mat']);[r,fs]=audioread([stem '.wav']);
        G=uw05_rx(r,fs);
        assert(isscalar(G) && G.start==1 && G.mode==m && G.crc==strcmp(kind{1},'good'));
        assert(isequal(G.bits(:),logical(K.frameBits(:))));
        assert(isequal(G.payload(:),logical(K.payloadBits(:))));
        % 人为反相并指定帧首，检查载波相位校正
        H=uw05_rx(-r,fs,1);assert(isequal(G.bits,H.bits));
    end
    dest=fullfile(out,name);load([dest '_rx.mat'],'F','stats','starts');
    truth=ref(strcmp(ref.mode,name),:);
    assert(isequal(starts,truth.start_1based) && isequal([F.seq]',truth.seq));
    assert(all([F.crc]) && all([F.mode]==m) && isequal([F.n]',truth.payload_bits));
    assert(isequal([F.samples]',truth.length_samples));
    received=vertcat(F.payload);assert(isequal(received,expected));
    [w,fw]=audioread([dest '_recovered.wav']);
    assert(fw==8000 && numel(w)==numel(x) && nnz(abs(w)>=1)==0);
    if m==0,first=w;else,assert(isequal(first,w));end
    % 模拟首尾漏检、单帧和连续丢失、CRC 拒绝、重复帧及乱序。
    J=F; J(8).crc=false;J(8).reason='crc_fail'; J([1,4,5,46])=[];
    J=[flipud(J);F(2)];
    [p,T,s]=uw05_audio(J,m,46,469);
    assert(s.lost==5 && s.duplicates==1 && numel(p)==numel(w));
    assert(isequal(find(~T.valid),[1;4;5;8;46]));
    assert(all(p(1:800)==0) && all(p(3201:4000)==0) && any(p(2401:3200)~=0));
    assert(max(abs(w(6401:7200)-p(6401:7200)))<1/32768);
    writetable(T,[dest '_loss_test.csv']);
    row=struct('mode',name,'correct_starts',numel(starts),'crc_pass',stats.crc_pass,...
        'loss_rate',stats.loss_rate,'valid_bits',stats.valid_bits,...
        'mismatch_bits',nnz(received~=expected),'tx_s',stats.duration_s,...
        'goodput_bps',stats.effective_bps,'speech_s',stats.audio_s,...
        'snr_dB',20*log10(norm(x)/norm(x-w)),'correlation',corrcoef_scalar(x,w),...
        'peak',max(abs(w)),'known_good',true,'bad_rejected',true,'loss_test_pass',true);
    rows(m+1)=row; %#ok<AGROW>
end
[u,fs]=audioread(fullfile(known,'mixed.wav')); D=uw05_rx(u,fs);
assert(isequal([D.start],[4808,11817]) && isequal([D.mode],[0,1]) && all([D.crc]));
writetable(struct2table(rows),fullfile(out,'verification.csv'));disp(struct2table(rows));
disp('PASS: CRC / blind sync / known bits / re-encode / identical PCM / loss and duplicate tests');
end

function c=corrcoef_scalar(x,w)
C=corrcoef(x,w);c=C(1,2);
end
function bits=encode_check(y)
% 从 demo.wav 重采样的双精度样本重编码，避免 input_8k.wav 的量化舍入。
bits=false(2*numel(y),1);
for j=1:numel(y)
    if mod(j-1,800)==0, q=0; step=.01;end
    err=y(j)-.9*q; neg=err<0; high=abs(err)>=step;
    bits(2*j-1:2*j)=[neg;high];
    q=.9*q+(1-2*neg)*(.5+high)*step;
    if high,step=min(.6,1.7*step);else,step=max(1/32768,.76*step);end
end
end
