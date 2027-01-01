function gain = voice_mask(power,noise)
% 小型单隐层网络估计每个频点的语音幅度掩码。仅依赖 MATLAB。
persistent net
if isempty(net)
    net = fitMask();
end
X = predictors(power,noise);
gain = reshape(max(0.10,min(1,net.W2*tanh(net.W1*X+net.b1)+net.b2)),size(power));
end

function X = predictors(power,noise)
ratio = log((power+1e-10)./(noise+1e-10));
local = movmean(ratio,5,1);
broad = movmean(ratio,19,1);
X = max(-3,min(3,[ratio(:),local(:),broad(:)]'/4));
end

function model = fitMask()
% 使用随工程交付的合成短句与随机有色噪声。固定随机种子，不读取声纹数据。
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
stream = RandStream('mt19937ar','Seed',104);
x = studio_read(fullfile(root,'UW05','tests','tts0.wav'),16000);
w = .54-.46*cos(2*pi*(0:511)'/512);
starts = 1:256:numel(x)-511;
frames = x((0:511)'+starts).*w;
signal = fft(frames);
signal = signal(1:257,:);
X = [];
Y = [];
for k=1:6
    noise = filter(1,[1 -0.15*k],randn(stream,size(frames)));
    noise = noise.*w;
    noise = noise*(norm(frames,'fro')/norm(noise,'fro'))*10^((6-4*k)/20);
    Z = fft(noise);
    Z = Z(1:257,:);
    X = [X,predictors(abs(signal+Z).^2,mean(abs(Z).^2,2))]; %#ok<AGROW>
    mask = abs(signal)./sqrt(abs(signal).^2+abs(Z).^2+eps);
    Y = [Y,mask(:)']; %#ok<AGROW>
end
W1 = randn(stream,12,3)*0.45;
b1 = zeros(12,1);
W2 = randn(stream,1,12)*0.1;
b2 = 0.5;
for step=1:650
    ix = randi(stream,size(X,2),1,384);
    A = tanh(W1*X(:,ix)+b1);
    err = (W2*A+b2-Y(ix))/numel(ix);
    grad = (W2'*err).*(1-A.^2);
    W2 = W2-0.12*err*A';
    b2 = b2-0.12*sum(err);
    W1 = W1-0.12*grad*X(:,ix)';
    b1 = b1-0.12*sum(grad,2);
end
model = struct('W1',W1,'W2',W2,'b1',b1,'b2',b2);
end
