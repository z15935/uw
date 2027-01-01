function reply = uw04_send06(event,port)
% 仅发送到本机。实际接收台使用 18606，测试可指定模拟服务端口。
if nargin<2
    port = 18606;
end
validateattributes(port,{'numeric'},{'scalar','integer','>=',1,'<=',65535});
assert(isscalar(event) && any(string(event.type)==["speaker","status"]),'只支持身份和状态事件。');
url = sprintf('http://127.0.0.1:%d/event',port);
options = weboptions('MediaType','application/json','CharacterEncoding','UTF-8','Timeout',4);
reply = webwrite(url,event,options);
end
