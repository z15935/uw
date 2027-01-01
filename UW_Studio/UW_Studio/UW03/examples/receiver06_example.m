%% Run on computer B, alongside member06's FULL receiver app.
% This file is a recipe. No HTTP requests execute unless you uncomment them.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
c=m03.defaults; options=c.receiver06;
sid='RX01'; % Must match the session coordinated by 05 and 06.

%% Ask06 to start the full receiver app, create RX01, then check its state.
% reply=m03.uw06_http('state',sid,[],options);
% disp(reply)

%% Publish actual fingerprint outcome after decoding music on B.
% s=load('music_library.mat','db');
% [events,audio]=m03.recognize_uw05(s.db,'QPSK_audio.jsonl',c.matcher);
% for k=1:numel(events)
%     m03.publish_music06(events(k),sid,options);
% end

%% Publish channel simulation metadata, labeled as simulation.
% [x,fs]=m03.read_wave('member02_tx.mat');
% [rx,report]=m03.channel(x,fs,c.channel);
% m03.publish_channel06(report,sid,options);

%% To change the port, keep the destination on the same computer.
% options.port=18606;
% No host setting is exposed: every request stays on 127.0.0.1.

disp('Recipe only. Start full UW06 receiver and uncomment the required call.');
