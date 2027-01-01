import os,sys
sys.path.insert(0, str(__import__('pathlib').Path(__file__).resolve().parents[1]))
from pathlib import Path
from unittest.mock import patch
from tempfile import TemporaryDirectory
import base64
import time
import threading
import json
with TemporaryDirectory(dir=Path(__file__).parent) as tmp:
    os.environ['SONAR_DATA']=tmp
    import server as s
    s.seed()
    cases=['未发现设备故障，无需支援','设备没有故障','不需要支援','未发生设备故障','求救信号已解除','设备故障已排除']
    assert all(not s.alarms(x) for x in cases)
    assert s.alarms('氧气不足') and s.alarms('未发现设备故障，但请求支援')==['求助']
    key=dict(sid='qa',uid='a',start_ms=0)
    s.ingest(dict(key,type='caption',text='需要支援',final=False))
    assert not s.snapshot('qa')['alerts']
    for i in range(2):
        s.ingest(dict(key,type='caption',text='设备故障，请求支援',final=True))
    s.ingest(dict(key,type='speaker',speaker='小林'))
    assert len(s.snapshot('qa')['alerts'])==1
    for user in ['A','B']:
        s.action('/ack',dict(key,operator=user))
    assert s.snapshot('qa')['alerts'][0]['operator']=='A'
    def hang(*args):
        time.sleep(.6)
        raise TimeoutError('simulated')
    result=[]
    with patch.object(s.model,'infer',side_effect=hang):
        t=threading.Thread(target=lambda:result.append(s.action('/ask',dict(sid='qa',question='谁请求支援？'))))
        t.start()
        for n in [0,1,1,3]:
            s.ingest(dict(key,type='pcm',rate=16000,seq=n,data=base64.b64encode(bytes(640)).decode()))
        assert t.is_alive() and len(s.record('qa','a'))==1964 and s.snapshot('qa')['rows'][0]['gaps']==1
        t.join()
    assert '小林' in result[0]['answer'] and '原文检索' in result[0]['source']
    print('timeout, duplicate, gap, alarm, ACK, later speaker OK')
    responses=[]
    for question in ['谁请求支援？','他在哪里？','生成摘要']:
        item=s.action('/ask',dict(sid='demo',question=question))
        assert 'Qwen' in item['source']
        print(item['answer'])
        responses.append(item)
    s.model.stop()
    assert '二号潜水员' in responses[0]['answer'] and '三号浮标' in responses[1]['answer'] and '设备故障' in responses[2]['answer']
    s.db.close()
    print('自检通过，音频、告警、去重、本地问答及超时回退均已验证。')
