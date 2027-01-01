"""Paced replay with edit-distance traceback. References never enter recognizer."""
from subtitles import ROOT,load_model,transcribe
import csv
import re
import statistics

def norm(s):
    return re.sub(r"[^\u4e00-\u9fff0-9a-zA-Z]","",s).lower()

def compare(a,b):
    a,b=norm(a),norm(b)
    d=[[0]*(len(b)+1) for _ in range(len(a)+1)]
    for i in range(len(a)+1):d[i][0]=i
    for j in range(len(b)+1):d[0][j]=j
    for i,x in enumerate(a,1):
        for j,y in enumerate(b,1):
            d[i][j]=min(d[i-1][j-1]+(x!=y),d[i-1][j]+1,d[i][j-1]+1)
    i,j=len(a),len(b)
    edits=[];S=D=I=0
    while i or j:
        if i and j and d[i][j]==d[i-1][j-1]+(a[i-1]!=b[j-1]):
            if a[i-1]!=b[j-1]:
                edits.append(f"第{i}字 {a[i-1]}→{b[j-1]}"); S+=1
            i-=1;j-=1
        elif i and d[i][j]==d[i-1][j]+1:
            edits.append(f"漏第{i}字 {a[i-1]}"); D+=1;i-=1
        else:
            edits.append(f"第{i}字后多 {b[j-1]}"); I+=1;j-=1
    return len(a),S,D,I,round((S+D+I)/len(a),5),"，".join(reversed(edits)) or "一致"

if __name__=="__main__":
    model=load_model()
    dest=ROOT/"results"/"subtitles"
    records=[]
    with (ROOT/"tests"/"references.csv").open(encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            sid=row["session_id"]
            print(sid, flush=True)
            events=transcribe(model, ROOT/row["file"], dest, sid)
            hyp="".join(e["text"] for e in events if e["type"]=="final")
            delay=next((e["emitted_ms"] for e in events if e["text"]),None)
            records.append([sid,row["category"],row["reference"],hyp,*compare(row["reference"],hyp),delay])
    with (dest/"cer.csv").open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.writer(f)
        w.writerow(["session_id","category","reference","hypothesis","N","S","D","I","CER","edits","first_ms"])
        w.writerows(records)
    for r in records:print(r)
    tts=records[2:]
    print("4 TTS micro CER",sum(sum(r[5:8]) for r in tts)/sum(r[4] for r in tts))
    print("median first display ms",statistics.median(r[-1] for r in tts if r[-1] is not None))
