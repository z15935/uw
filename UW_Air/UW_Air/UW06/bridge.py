"""Python client for team members 03/04/05. Requires only the standard library."""
import base64
import http.client
import json
import os


class Receiver:
    """One connection per producer thread. Send audio packets in order."""
    def __init__(self, sid, port=None):
        self.sid=sid
        self.conn=http.client.HTTPConnection('127.0.0.1',port or int(os.getenv('SONAR_PORT','18606')),timeout=4)

    def send(self, kind, **fields):
        msg=json.dumps(dict(sid=self.sid,type=kind,**fields)).encode()
        for attempt in range(2):
            try:
                self.conn.request('POST','/event',msg,{'Content-Type':'application/json'})
                response=self.conn.getresponse()
                data=json.loads(response.read())
                if response.status!=200:
                    raise ValueError(data.get('error','接收端拒绝了这条消息'))
                return data
            except (OSError,http.client.HTTPException):
                self.conn.close()
                if attempt:
                    raise

    def pcm(self, uid, start_ms, seq, samples, rate=16000):
        return self.send('pcm',uid=uid,start_ms=start_ms,seq=seq,rate=rate,
                         data=base64.b64encode(samples).decode())

    def caption(self, uid, start_ms, text, final=True):
        return self.send('caption',uid=uid,start_ms=start_ms,text=text,final=final)

    def speaker(self, uid, start_ms, name, score=None):
        return self.send('speaker',uid=uid,start_ms=start_ms,speaker=name,score=score)

    def status(self, **fields):
        return self.send('status',fields=fields)
