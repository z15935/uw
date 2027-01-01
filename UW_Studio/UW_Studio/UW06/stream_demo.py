"""Replay local synthesized audio through the same HTTP input used by members 04 and 05."""
import datetime
import json
import os
import time
import urllib.request
import wave
from pathlib import Path
from bridge import Receiver

port=int(os.getenv('SONAR_PORT','18606'))
url=f'http://127.0.0.1:{port}'
local=urllib.request.build_opener(urllib.request.ProxyHandler({}))
try:
    with local.open(url+'/state?sid=demo',timeout=3) as resp:
        demo=json.load(resp)['rows']
except OSError:
    print('请先启动接收端，等主页打开后再运行实时演示。')
    raise SystemExit(1)
sid='演练-'+datetime.datetime.now().strftime('%m%d-%H%M%S')
rx=Receiver(sid)
rx.status(来源='模拟 04 / 05 · 合成语音',采样率='16 kHz',测试='本机分包')
print('会话编号',sid,flush=True)
print('在接收台点击“会话记录”，选中最新演练，点击播放键开始监听。',flush=True)
if not os.getenv('SONAR_AUTO'):
    input('接收台显示“实时监听”后，回到本窗口按回车开始发送。')
begin=time.monotonic()
for i,row in enumerate(demo):
    key=(row['uid'],row['start'])
    with wave.open(str(Path(__file__).parent/'demo'/f'{i}.wav')) as f:
        seq=0
        while data:=f.readframes(1280):
            target=begin+row['start']/1000+seq*.08
            time.sleep(max(0,target-time.monotonic()))
            rx.pcm(*key,seq,data,f.getframerate())
            if seq==8:
                rx.caption(*key,row['text'][:6],False)
            if seq==17:
                rx.speaker(*key,row['speaker'])
            seq+=1
    rx.caption(*key,row['text'])
    print(row['time'],row['speaker'],row['text'],flush=True)
rx.status(测试='分包演示完毕')
print('发送完毕。点击接收台停止键即可回放。')
