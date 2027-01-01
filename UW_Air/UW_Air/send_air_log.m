function send_air_log(logFile,port)
% 从已经生成的事件文件重试向 B 机本地服务提交，保持相同会话及包序号。
if nargin<2, port=18606; end
url = sprintf('http://127.0.0.1:%d/event',port);
options = weboptions('MediaType','application/json','CharacterEncoding','UTF-8','Timeout',4);
lines = readlines(logFile,'EmptyLineRule','skip','Encoding','UTF-8');
for k=1:numel(lines)
    webwrite(url,jsondecode(lines(k)),options);
end
end
