function bits = uw_bits(numbers,width)
% 每个非负整数高位先发
v = double(numbers(:));
assert(all(v>=0 & v<2^width & v==fix(v)));
bits = reshape(mod(floor(v./2.^(width-1:-1:0)),2).',[],1)>0;
end