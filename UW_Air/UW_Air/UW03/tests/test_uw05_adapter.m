function report=test_uw05_adapter
%TEST_UW05_ADAPTER Exercise timeline breaks, concealed data and JSONL integration.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
c=m03.defaults; inputs=fullfile(root,'integration_inputs','UW05_results');
out=fullfile(root,'results','uw05_adapter_test'); if ~isfolder(out), mkdir(out); end
file=fullfile(inputs,'QPSK_audio.jsonl');
s=m03.read_uw05(file);
assert(s.events==46 && isscalar(s.runs) && numel(s.runs.x)==36469);
assert(s.runs.startSeconds==0 && s.runs.endSeconds==36469/8000);
lines=readlines(file); lines=lines(strlength(strtrim(lines))>0);
rows=cellfun(@jsondecode,cellstr(lines),'UniformOutput',false);
for k=1:numel(rows), rows{k}.file=fullfile(inputs,rows{k}.file); end
rows{11}.concealed=true; rows{11}.status='crc_fail';
lossFile=fullfile(out,'concealed.jsonl'); writeEvents(lossFile,rows);
loss=m03.read_uw05(lossFile);
assert(loss.concealedBlocks==1 && numel(loss.runs)==2);
assert(loss.runs(1).endSeconds==1 && loss.runs(2).startSeconds==1.1);
gapRows=rows; gapRows(11)=[];
gapFile=fullfile(out,'gap.jsonl'); writeEvents(gapFile,gapRows);
gap=m03.read_uw05(gapFile); assert(numel(gap.runs)==2);
overlap=rows; overlap{2}=overlap{1};
overlapFile=fullfile(out,'overlap.jsonl'); writeEvents(overlapFile,overlap);
try
    m03.read_uw05(overlapFile); error('m03:ExpectedFailure','Bad event stream accepted.');
catch problem
    assert(strcmp(problem.identifier,'m03:UW05Events'));
end
% An empty synthetic database tests real audio consumption and event schema.
% It cannot recognize or claim that speech is music.
db=struct('parameters',c.fingerprint,'hash',zeros(0,1,'uint32'), ...
    'track',zeros(0,1,'uint32'),'anchor',zeros(0,1),'tracks',struct([]));
[events,~]=m03.recognize_uw05(db,file,c.matcher);
assert(isscalar(events) && ~events.result.recognized);
assert(strcmp(events.session_id,'UW05_QPSK') && events.end_ms==4558.625);
assert(isequal(events.source_seqs,0:45));
report=struct('passed',true,'events',46,'samples',36469, ...
    'concealedBreaks',true,'missingBlockBreaks',true,'overlapRejected',true, ...
    'member06EventSchemaPassed',true,'musicAccuracyMeasured',false);
m03.write_json(fullfile(out,'adapter_report.json'),report);
disp('PASS: UW05 JSONL slicing / loss boundaries / member06 event fields.');
end
function writeEvents(file,rows)
fid=fopen(file,'w','n','UTF-8'); cleanup=onCleanup(@()fclose(fid));
for k=1:numel(rows), fprintf(fid,'%s\n',jsonencode(rows{k})); end
end
