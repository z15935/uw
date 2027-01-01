%% Member 03 integration examples (no audio output, no network by default).
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
c=m03.defaults;

%% 02 -> 03: authoritative MAT input has x, fs and optional meta.
% [x,fs,meta]=m03.read_wave('member02_tx.mat');
% [y,report,h]=m03.channel(x,fs,c.channel);
% m03.save_wave('member04_simulation_input',y,fs,report);

%% 05 -> 03 -> 06: audio only; no title is sent through the communication frame.
% s=load('music_library.mat','db');
% [recovered,fs]=m03.read_wave('member05_music_segment.wav');
% event=m03.recognize_recovered(s.db,recovered,fs,'session01_segment03',12.5,c.matcher);
% m03.write_json('member06_music_event.json',event);

%% Laboratory UDP only. Run receiver first in another MATLAB instance/computer.
% c.poolMode=false; c.udp.port=23003;
% [x,fs,report]=m03.udp_receive(c,'member04_lab_input');
% c.udp.host='192.168.1.20';
% report=m03.udp_send(x,fs,c);

%% Safe offline probe generation. Does not start the speaker.
[probe,meta]=m03.make_sweep(48000,1000,6000,2,.05);
disp(meta); disp(size(probe));
