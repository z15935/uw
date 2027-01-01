function write_json(file,value)
folder = fileparts(file);
if ~isempty(folder) && ~isfolder(folder), mkdir(folder); end
fid = fopen(file,'w','n','UTF-8');
assert(fid>=0,'m03:FileWrite','Cannot write %s.',file);
cleanup = onCleanup(@()fclose(fid));
fwrite(fid,unicode2native(jsonencode(value,PrettyPrint=true),'UTF-8'),'uint8');
end
