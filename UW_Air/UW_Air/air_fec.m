function out = air_fec(input,decode)
% 约束长度 5、码率 1/2 的卷积码。输入软值为正时偏向比特 0。
persistent prevA prevB signA signB
if ~decode
    x = [double(input(:)); zeros(4,1)];
    out = mod([filter([1 1 0 0 1],1,x),filter([1 0 1 1 1],1,x)],2);
    return
end
if isempty(prevA)
    state = (0:15)';
    prevA = floor(state/2)+1;
    prevB = prevA+8;
    a = bitget(state,1);
    signA = 1-2*mod([a+bitget(state,2),a+bitget(state,3)+bitget(state,4)],2);
    signB = -signA;
end
cost = [0;inf(15,1)];
trace = zeros(16,size(input,1));
for k=1:size(input,1)
    z = input(k,:).';
    first = cost(prevA)-signA*z;
    second = cost(prevB)-signB*z;
    cost = min(first,second);
    trace(:,k) = prevA + 8*(second<first);
end
state = 1;
bits = false(size(input,1),1);
for k=size(input,1):-1:1
    bits(k) = mod(state-1,2)==1;
    state = trace(state,k);
end
out = bits(1:end-4);
end
