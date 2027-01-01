function f = uw_tx(payloadBits,mode,seq,c,damage)
% f = uw_tx(payloadBits,'QPSK',7,uw_config(),false)
% payloadBits 为偶数个 0/1；damage=true 时在 CRC 生成后翻转载荷首位。
if nargin<4 || isempty(c), c=uw_config(); end
if nargin<5, damage=false; end
mode = upper(char(mode));
assert(ismember(string(mode),["BPSK","QPSK"]),'Unknown mode');
assert(isscalar(seq) && isvector(payloadBits) && ~isempty(payloadBits));
assert(all(payloadBits==0 | payloadBits==1) && mod(numel(payloadBits),2)==0);
isQ = strcmp(mode,'QPSK');
p = logical(payloadBits(:));
header = [uw_bits(double(isQ),8); uw_bits(seq,16); uw_bits(numel(p),16)];
crc = uw_crc([header;p]);
if damage, p(1)=~p(1); end
prefix = [c.preambleBits;header];
body = [p;crc];
a = 1-2*double(body);
if isQ, a = (a(1:2:end)+1i*a(2:2:end))/sqrt(2); end
symbols = [1-2*double(prefix);a];
x = uw_carrier(symbols,c);
gain = c.frameRms/sqrt(mean(x.^2));
x = x*gain;
assert(max(abs(x))<1,'Reduce c.frameRms, waveform would clip.');
f = struct('txWave',x,'FsWave',c.FsWave,'FsSpeech',c.FsSpeech,...
    'fc',c.fc,'Rs',c.Rs,'sps',c.sps,'mode',mode,'seq',seq,...
    'preambleBits',c.preambleBits,'preambleWave',c.preambleWave,...
    'headerBits',header,'payloadBits',p,'crcBits',crc,...
    'frameBits',[prefix;body],'symbols',symbols,'expectedCRC',~damage,...
    'gain',gain,'cfg',c);
end