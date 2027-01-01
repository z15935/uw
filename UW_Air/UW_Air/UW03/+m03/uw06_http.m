function [reply,requestInfo]=uw06_http(action,sid,fields,options)
%UW06_HTTP UW06's documented status/state API, fixed to the B computer loopback.
% This does not carry data between computers and is allowed during pool mode.
% No proxy, redirect, authentication, automatic POST retry, or alternate host.
if nargin<3, fields=[]; end
if nargin<4, c=m03.defaults; options=c.receiver06; end
validateattributes(options.port,{'numeric'},{'scalar','integer','>=',1,'<=',65535});
validateattributes(options.timeoutSeconds,{'numeric'},{'scalar','finite','>',0,'<=',30});
assert((ischar(sid) && isrow(sid)) || (isstring(sid) && isscalar(sid) && ~ismissing(sid)), ...
    'm03:UW06Session','sid must be a nonempty character row or string scalar.');
sid=char(sid);
assert(~isempty(strtrim(sid)) && numel(sid)<=128 && ~any(double(sid)<32), ...
    'm03:UW06Session','sid is empty, too long, or contains control characters.');
base=sprintf('http://127.0.0.1:%d',options.port);
switch action
    case 'status'
        assert((isa(fields,'containers.Map') && fields.Count>0) || ...
            (isstruct(fields) && isscalar(fields) && ~isempty(fieldnames(fields))), ...
            'm03:UW06Fields','Status fields must be a nonempty struct or containers.Map.');
        if isstruct(fields)
            names=fieldnames(fields); values=struct2cell(fields);
            fields=containers.Map(names,values);
        end
        keys=fields.keys;
        for k=1:numel(keys)
            key=keys{k}; value=fields(key);
            assert(ischar(key) && ~isempty(strtrim(key)) && numel(key)<=128, ...
                'm03:UW06Fields','Status keys must be short nonempty text.');
            validText=(ischar(value) && (isrow(value) || isempty(value))) || ...
                (isstring(value) && isscalar(value) && ~ismissing(value));
            validNumber=(isnumeric(value) || islogical(value)) && isscalar(value) && ...
                isreal(value) && isfinite(double(value));
            assert(validText || validNumber,'m03:UW06Fields', ...
                'Status values must be text or finite scalar numbers/booleans.');
        end
        body=struct('sid',sid,'type','status','fields',fields);
        wire=jsonencode(body); uri=matlab.net.URI([base '/event']);
        headers=matlab.net.http.field.ContentTypeField('application/json; charset=UTF-8');
        payload=matlab.net.http.MessageBody;
        payload.Payload=unicode2native(wire,'UTF-8');
        request=matlab.net.http.RequestMessage('POST',headers,payload);
    case 'state'
        uri=matlab.net.URI([base '/state']);
        uri.Query=matlab.net.QueryParameter('sid',sid);
        request=matlab.net.http.RequestMessage('GET'); wire='';
    otherwise
        error('m03:UW06Action','Only status and state actions are supported.');
end
httpOptions=matlab.net.http.HTTPOptions('UseProxy',false,'MaxRedirects',0, ...
    'Authenticate',false,'ConnectTimeout',options.timeoutSeconds, ...
    'ResponseTimeout',options.timeoutSeconds,'DataTimeout',options.timeoutSeconds, ...
    'ConvertResponse',false);
try
    response=request.send(uri,httpOptions);
catch problem
    error('m03:UW06Unavailable','Local UW06 receiver unavailable: %s',problem.message);
end
status=double(response.StatusCode); raw=response.Body.Data;
if isa(raw,'uint8') || isa(raw,'int8')
    text=native2unicode(uint8(raw(:).'),'UTF-8');
elseif ischar(raw) || isstring(raw)
    text=char(raw);
else
    text='';
end
try
    reply=jsondecode(text);
catch
    error('m03:UW06Response','UW06 returned HTTP %d with a non-JSON response.',status);
end
if status~=200
    detail=text;
    if isstruct(reply) && isfield(reply,'error'), detail=char(string(reply.error)); end
    error('m03:UW06Rejected','UW06 returned HTTP %d: %s',status,detail);
end
requestInfo=struct('destination',char(uri),'method',char(request.Method), ...
    'statusCode',status,'sid',sid,'requestJson',wire, ...
    'transport','B_COMPUTER_LOOPBACK_HTTP_NOT_UNDERWATER');
end
