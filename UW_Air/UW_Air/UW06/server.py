"""Sonar06 receiver. All endpoints are loopback-only; audio and model use independent requests."""
import base64
import io
import json
import mimetypes
import os
import re
import sqlite3
import sys
import threading
import time
import wave
import webbrowser
from collections import deque
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from assistant_local import ROOT, alarms, answer, model

PORT = int(os.getenv('SONAR_PORT','18606'))
HOST = '127.0.0.1'
URL = f'http://{HOST}:{PORT}'
DATA = Path(os.getenv('SONAR_DATA',ROOT/'records'))
DATA.mkdir(exist_ok=True,parents=True)
lock = threading.Condition()
packets = deque()
queued_bytes = 0
serial = 0
version = 0
db = sqlite3.connect(DATA/'receiver.db',check_same_thread=False)
db.row_factory = sqlite3.Row
db.executescript("""
PRAGMA journal_mode=WAL;
CREATE TABLE IF NOT EXISTS sessions(sid TEXT PRIMARY KEY, created TEXT, meta TEXT DEFAULT '{}');
CREATE TABLE IF NOT EXISTS lines(sid TEXT, uid TEXT, start INT, speaker TEXT DEFAULT '', score REAL,
 text TEXT DEFAULT '', final INT DEFAULT 0, rate INT DEFAULT 16000, seq INT DEFAULT -1,
 size INT DEFAULT 0, gaps INT DEFAULT 0, PRIMARY KEY(sid,uid));
CREATE TABLE IF NOT EXISTS audio(sid TEXT,uid TEXT,seq INT,pcm BLOB,PRIMARY KEY(sid,uid,seq));
CREATE TABLE IF NOT EXISTS alerts(sid TEXT,uid TEXT,tags TEXT,created TEXT,ack TEXT DEFAULT '',
 operator TEXT DEFAULT '',original TEXT,PRIMARY KEY(sid,uid));
CREATE TABLE IF NOT EXISTS chats(sid TEXT,created TEXT,result TEXT);
CREATE TABLE IF NOT EXISTS events(sid TEXT,created TEXT,data TEXT);
""")
DEMO = ['这里是一号潜水员，已到达东侧浮标，准备检查管线。','二号收到。我在三号浮标下方，深度八米。',
        '东侧管线检查完毕，未发现设备故障，无需支援。','二号报告，照明设备故障，请求支援。',
        '一号收到，正在前往三号浮标，预计两分钟到达。']


def now():
    return datetime.now().isoformat(timespec='seconds')


def stamp(ms):
    secs=ms//1000
    return f'{secs//3600:02}:{secs//60%60:02}:{secs%60:02}'


def valid_id(value):
    if not isinstance(value,str) or not re.fullmatch(r'[\w.-]{1,70}',value):
        raise ValueError('会话和语句编号只接受字母、汉字、数字、点、下划线和短横线')
    return value


def changed():
    global version
    version+=1
    lock.notify_all()


def add_session(sid):
    db.execute('INSERT OR IGNORE INTO sessions(sid,created) VALUES (?,?)',(sid,now()))


def ingest(event, demo=False):
    global serial, queued_bytes
    sid=valid_id(event['sid'])
    if sid=='demo' and not demo:
        raise ValueError('demo 为演示会话，请使用新的 sid')
    kind=event['type']
    with lock,db:
        add_session(sid)
        if kind=='status':
            fields=event['fields']
            if not isinstance(fields,dict) or len(json.dumps(fields))>8000:
                raise ValueError('状态字段过长')
            meta=json.loads(db.execute('SELECT meta FROM sessions WHERE sid=?',(sid,)).fetchone()[0])
            meta.update(fields)
            db.execute('UPDATE sessions SET meta=? WHERE sid=?',(json.dumps(meta),sid))
        else:
            uid=valid_id(event['uid'])
            start=int(event['start_ms'])
            if not 0<=start<=604800000:
                raise ValueError('start_ms 越界')
            key=(sid,uid)
            db.execute('INSERT OR IGNORE INTO lines(sid,uid,start) VALUES (?,?,?)',(*key,start))
            old=db.execute('SELECT * FROM lines WHERE sid=? AND uid=?',key).fetchone()
            if old['start']!=start:
                raise ValueError('同一句的 start_ms 须一致')
            if kind=='pcm':
                rate,seq=int(event['rate']),int(event['seq'])
                pcm=base64.b64decode(event['data'],validate=True)
                if not 8000<=rate<=96000 or not pcm or len(pcm)%2 or len(pcm)>rate*60 or seq<0:
                    raise ValueError('请检查 PCM16 格式、序号与采样率')
                if seq<=old['seq']:
                    return {'duplicate':True}
                if old['size'] and rate!=old['rate']:
                    raise ValueError('同一句的采样率须一致')
                gap=seq-old['seq']-1
                db.execute('INSERT INTO audio VALUES (?,?,?,?)',(*key,seq,pcm))
                db.execute('UPDATE lines SET rate=?,seq=?,size=size+?,gaps=gaps+? WHERE sid=? AND uid=?',
                           (rate,seq,len(pcm),gap,*key))
                if not demo:
                    serial+=1
                    packets.append(dict(n=serial,sid=sid,uid=uid,rate=rate,data=event['data']))
                    queued_bytes+=len(event['data'])
                    while len(packets)>1200 or queued_bytes>12_000_000:
                        queued_bytes-=len(packets.popleft()['data'])
                changed()
                return {'accepted':seq,'gaps':gap}
            if kind=='speaker':
                name=str(event['speaker']).strip()[:50]
                score=event.get('score')
                if score is not None and not -1<=float(score)<=1:
                    raise ValueError('相似度超出范围')
                db.execute('UPDATE lines SET speaker=?,score=? WHERE sid=? AND uid=?',(name,score,*key))
            elif kind=='caption':
                text=str(event['text']).strip()
                if not text or len(text)>2048 or not isinstance(event['final'],bool):
                    raise ValueError('请检查字幕和 final')
                if old['final']:
                    if event['final'] and old['text']!=text:
                        raise ValueError('该句已定稿，请核对 uid')
                    return {'duplicate':True}
                db.execute('UPDATE lines SET text=?,final=? WHERE sid=? AND uid=?',(text,event['final'],*key))
                tags=alarms(text) if event['final'] else []
                if tags:
                    db.execute('INSERT OR IGNORE INTO alerts(sid,uid,tags,created,original) VALUES (?,?,?,?,?)',
                               (*key,' · '.join(tags),now(),text))
            else:
                raise ValueError('未知事件类型')
        db.execute('INSERT INTO events VALUES (?,?,?)',(sid,now(),json.dumps(event,ensure_ascii=False)))
        changed()
        return {'ok':True}


def seed():
    if db.execute("SELECT COUNT(*) FROM lines WHERE sid='demo' AND final=1").fetchone()[0]==len(DEMO):
        return
    offset=0
    for i,text in enumerate(DEMO):
        with wave.open(str(ROOT/'demo'/f'{i}.wav')) as f:
            rate=f.getframerate()
            samples=f.readframes(f.getnframes())
        key=dict(sid='demo',uid=f'd{i}',start_ms=offset)
        ingest(dict(key,type='pcm',seq=0,rate=rate,data=base64.b64encode(samples).decode()),True)
        ingest(dict(key,type='speaker',speaker=['一号潜水员','二号潜水员'][i%2]),True)
        ingest(dict(key,type='caption',text=text,final=True),True)
        offset+=round(len(samples)*500/rate)
    ingest(dict(sid='demo',type='status',fields={'来源':'本地合成语音','身份':'演示标签','字幕':'预置定稿'}),True)


def snapshot(sid,export=False):
    with lock:
        sessions=[dict(r) for r in db.execute('SELECT * FROM sessions ORDER BY rowid DESC')]
        selected=next((s for s in sessions if s['sid']==sid),None)
        if not selected:
            raise ValueError('未知会话')
        rows=[dict(r) for r in db.execute('SELECT * FROM lines WHERE sid=? ORDER BY start,rowid',(sid,))]
        for r in rows:
            r['time']=stamp(r['start'])
            r['duration']=round(r['size']*500/r['rate'])
        result=dict(sid=sid,rows=rows,version=version,serial=serial,meta=json.loads(selected['meta']),
                    sessions=[dict(sid=r['sid'],created=r['created']) for r in sessions],
                    alerts=[dict(r) for r in db.execute('SELECT * FROM alerts WHERE sid=? ORDER BY rowid DESC',(sid,))],
                    chats=[dict(json.loads(r['result']),created=r['created']) for r in db.execute(
                        'SELECT * FROM chats WHERE sid=? ORDER BY rowid',(sid,))])
        if export:
            result.pop('sessions')
            result['events']=[dict(time=r['created'],event=json.loads(r['data'])) for r in db.execute(
                'SELECT * FROM events WHERE sid=? ORDER BY rowid',(sid,))]
        return result


def record(sid,uid):
    with lock:
        header=db.execute('SELECT rate,size FROM lines WHERE sid=? AND uid=?',(sid,uid)).fetchone()
        if not header or not header['size']:
            raise ValueError('尚未收到音频')
        data=b''.join(r[0] for r in db.execute('SELECT pcm FROM audio WHERE sid=? AND uid=? ORDER BY seq',(sid,uid)))
    out=io.BytesIO()
    with wave.open(out,'wb') as wav:
        wav.setparams((1,2,header['rate'],0,'NONE',''))
        wav.writeframes(data)
    return out.getvalue()


def action(path,event):
    if path=='/event':
        return ingest(event)
    sid=valid_id(event['sid'])
    if path=='/new' and sid!='demo':
        with lock,db:
            add_session(sid)
            changed()
        return {'sid':sid}
    if path=='/ask':
        state=snapshot(sid)
        q=str(event['question']).strip()[:400]
        if not q:
            raise ValueError('请输入问题')
        result=answer([r for r in state['rows'] if r['final']],q,state['chats'],event.get('ai',True))
        with lock,db:
            db.execute('INSERT INTO chats VALUES (?,?,?)',(sid,now(),json.dumps(result,ensure_ascii=False)))
            changed()
        return result
    if path=='/ack':
        operator=str(event['operator']).strip()[:32]
        if not operator:
            raise ValueError('请填写确认人')
        with lock,db:
            cur=db.execute("UPDATE alerts SET ack=?,operator=? WHERE sid=? AND uid=? AND ack=''",
                           (now(),operator,sid,valid_id(event['uid'])))
            if cur.rowcount:
                db.execute('INSERT INTO events VALUES (?,?,?)',(sid,now(),json.dumps(dict(event,type='ack'))))
                changed()
        return {'updated':bool(cur.rowcount)}
    raise ValueError('未知操作')


class Receiver(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self,*args):
        pass

    def send(self,data,kind='application/json; charset=utf-8',code=200):
        raw=data if isinstance(data,bytes) else json.dumps(data,ensure_ascii=False,allow_nan=False).encode()
        self.send_response(code)
        self.send_header('Content-Type',kind)
        self.send_header('Content-Length',str(len(raw)))
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Security-Policy',"default-src 'self'; img-src 'self' data:; media-src 'self' blob:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(raw)

    def do_POST(self):
        try:
            if self.headers.get('Origin',URL)!=URL or self.headers.get_content_type()!='application/json':
                return self.send({'error':'仅接受本机 JSON'},code=403)
            size=int(self.headers['Content-Length'])
            if not 0<size<=8_000_000:
                raise ValueError('消息大小错误')
            data=json.loads(self.rfile.read(size))
            if not isinstance(data,dict):
                raise ValueError('需要 JSON 对象')
            self.send(action(self.path,data))
        except (ValueError,KeyError,TypeError,OverflowError) as exc:
            self.send({'error':str(exc)},code=400)

    def do_GET(self):
        try:
            uri=urlsplit(self.path)
            params={k:v[0] for k,v in parse_qs(uri.query).items()}
            sid=valid_id(params.get('sid','demo'))
            if uri.path in ('/','/app.js','/icons.js','/style.css'):
                name=uri.path[1:] or 'index.html'
                self.send((ROOT/'web'/name).read_bytes(),mimetypes.guess_type(name)[0]+'; charset=utf-8')
            elif uri.path in ('/state','/export'):
                self.send(snapshot(sid,uri.path=='/export'))
            elif uri.path=='/audio':
                self.send(record(sid,valid_id(params['uid'])),'audio/wav')
            elif uri.path=='/listen':
                n=int(params['after'])
                v=int(params['v'])
                with lock:
                    lock.wait_for(lambda: serial!=n or version!=v,timeout=3)
                    out=dict(n=serial,v=version,chunks=[p for p in packets if p['n']>n and p['sid']==sid],
                             overflow=bool(packets and n<packets[0]['n']-1))
                self.send(out)
            elif uri.path=='/health':
                self.send({'name':'Sonar06','version':1})
            else:
                self.send({'error':'unknown'},code=404)
        except (ValueError,KeyError,TypeError) as exc:
            self.send({'error':str(exc)},code=400)
        except (ConnectionError,TimeoutError):
            pass


if __name__=='__main__':
    seed()
    print('Sonar06   '+URL+'   |   Ctrl+C to exit',flush=True)
    try:
        server=ThreadingHTTPServer((HOST,PORT),Receiver)
    except OSError:
        import http.client
        c=http.client.HTTPConnection(HOST,PORT,timeout=2)
        c.request('GET','/health')
        if json.loads(c.getresponse().read()).get('name')=='Sonar06':
            webbrowser.open(URL)
            sys.exit(0)
        raise
    if '--headless' not in sys.argv:
        webbrowser.open(URL)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        model.stop()

