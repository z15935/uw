function report=test_uw06_adapter(port,outFolder)
%TEST_UW06_ADAPTER Uses an explicitly started local contract stub, not UW06 app.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
if ~isfolder(outFolder), mkdir(outFolder); end
c=m03.defaults; options=c.receiver06; options.port=port; options.timeoutSeconds=2;
assert(c.poolMode); % Loopback coordination must work while cross-computer UDP is off.
sid='本机测试_RX01';
[first,info]=m03.uw06_http('state',sid,[],options);
assert(first.mock && first.statusEvents==0 && info.statusCode==200);
assert(startsWith(info.destination,'http://127.0.0.1:'));
result=struct('recognized',false,'title','未知曲目', ...
    'candidateTitle','不得发布候选曲名','score',.03,'votes',4,'elapsedSeconds',.01);
event=struct('segmentId','UW05_QPSK_music_001','startSeconds',1.1, ...
    'endSeconds',4.6,'session_id','UW05_QPSK','result',result);
[reply,message]=m03.publish_music06(event,sid,options);
assert(reply.ok && strcmp(message.fields('识曲结果'),'未知曲目'));
assert(~contains(message.request.requestJson,'不得发布候选曲名'));
assert(contains(message.request.requestJson,'本机测试_RX01') && ...
    contains(message.request.requestJson,'识曲结果'));
result.recognized=true; result.title='local_test_fixture'; event.result=result;
m03.publish_music06(event,sid,options);
[~,channelReport]=m03.channel([.1;0;-.1;0],8000,c.channel);
m03.publish_channel06(channelReport,sid,options);
channelReport.parameters.snrDb=Inf; channelReport.measuredSnrDb=Inf;
m03.publish_channel06(channelReport,sid,options);
[state,~]=m03.uw06_http('state',sid,[],options);
assert(state.statusEvents==4 && strcmp(state.lastSid,sid));
assertError(@()m03.uw06_http('state','REJECT',[],options),'m03:UW06Rejected');
assertError(@()m03.uw06_http('state','REDIRECT',[],options),'m03:UW06Rejected');
assertError(@()m03.uw06_http('pcm',sid,[],options),'m03:UW06Action');
assertError(@()m03.uw06_http('status',sid,struct('bad',NaN),options),'m03:UW06Fields');
assertError(@()m03.uw06_http('state','',[],options),'m03:UW06Session');
report=struct('passed',true,'matlabVersion',version,'localMockPort',port, ...
    'unicodeJSONPassed',true,'unknownHidesCandidate',true,'poolModeCompatible',true, ...
    'statusMessages',state.statusEvents,'httpRejectionHandled',true, ...
    'redirectFollowed',false,'actualReceiver06Tested',false, ...
    'scope','Documented HTTP contract tested against local stub, not full receiver UI.');
m03.write_json(fullfile(outFolder,'uw06_adapter_report.json'),report);
disp('PASS: UW06 loopback HTTP / UTF-8 / status mapping / rejected responses / redirects.');
end
function assertError(action,identifier)
try
    action(); error('m03:ExpectedError','Expected %s.',identifier);
catch problem
    assert(strcmp(problem.identifier,identifier),'Unexpected %s: %s',problem.identifier,problem.message);
end
end
