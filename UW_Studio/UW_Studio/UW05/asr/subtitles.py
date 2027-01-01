"""8 kHz mono PCM -> incremental Chinese subtitles. No network or microphone."""
import argparse
import array
import json
import sys
import time
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE / ".packages"))
from vosk import Model, KaldiRecognizer, SetLogLevel

def load_model():
    SetLogLevel(-1)
    import os
    model_dir=HERE / "vosk-model-small-cn-0.22"
    # Vosk on Windows requires an ASCII model path. Resolve relative to project.
    return Model(os.path.relpath(model_dir))

def stamp(ms):
    s, ms = divmod(round(ms), 1000)
    m, s = divmod(s, 60)
    h, m = divmod(m, 60)
    return f"{h:02}:{m:02}:{s:02},{ms:03}"

def srt(events):
    finals = [e for e in events if e["type"] == "final"]
    return "\n".join(f"{i}\n{stamp(e['start_ms'])} --> {stamp(e['end_ms'])}\n{e['text']}\n"
                     for i, e in enumerate(finals, 1))

class Stream:
    """One recognizer per session. Feed signed little-endian PCM16 in sequence."""
    def __init__(self, model, session, emit, raw):
        self.rec = KaldiRecognizer(model, 16000)
        self.rec.SetWords(True)
        self.emit, self.raw, self.session = emit, raw, session
        self.samples = self.start = self.segment = 0
        self.last, self.previous, self.seq = "", None, -1

    def feed(self, pcm, seq):
        if seq <= self.seq:
            return  # Duplicate audio block. Never remove repetitions in speech.
        if seq != self.seq + 1:
            raise ValueError("Supply missing audio blocks with concealment first")
        self.seq = seq
        src = array.array("h", pcm)
        dst = array.array("h")
        for a in src:
            if self.previous is None:
                self.previous = a
            dst.extend(((self.previous+a)//2, a))
            self.previous = a
        self.samples += len(src)
        if self.rec.AcceptWaveform(dst.tobytes()):
            self._publish(self.rec.Result(), True)
        else:
            self._publish(self.rec.PartialResult(), False)

    def finish(self):
        self._publish(self.rec.FinalResult(), True)

    def _publish(self, response, final):
        r = json.loads(response)
        end = self.samples/8
        self.raw({"session_id": self.session, "seq": self.seq, "audio_ms": end,
                  "final": final, "result": r})
        text = "".join(r.get("text" if final else "partial", "").split())
        if not final and text == self.last:
            return
        start = self.start
        if final:
            words = r.get("result", [])
            if words:
                start = max(start, round(words[0]["start"]*1000))
                end = min(end, round(words[-1]["end"]*1000))
            if end <= start:
                start, end = self.start, self.samples/8
            self.start = end
        if text or self.last:
            self.emit({"session_id": self.session, "type": "final" if final and text else
                       ("clear" if not text else "partial"), "segment_id": self.segment,
                       "start_ms": start, "end_ms": end, "text": text})
        self.last = "" if final else text
        if final:
            self.segment += 1

def transcribe(model, path, dest, session, play=False, timed=True):
    dest.mkdir(exist_ok=True, parents=True)
    def output(suffix):
        return dest / (session + suffix)
    events, raw = [], []
    def show(e):
        print(f"{e['type']:7} {e['start_ms']/1000:.2f}–{e['end_ms']/1000:.2f} s  {e['text']}", flush=True)
        e["emitted_ms"] = round((time.perf_counter()-zero)*1000, 2)
        events.append(e)
    stream = Stream(model, session, show, raw.append)
    with wave.open(str(path), "rb") as w:
        if (w.getframerate(),w.getnchannels(),w.getsampwidth()) != (8000,1,2):
            raise ValueError("Expected WAV PCM16 8000 Hz mono")
        if play:
            import winsound
            winsound.PlaySound(str(path), winsound.SND_FILENAME | winsound.SND_ASYNC)
        zero=time.perf_counter()
        i=0
        while pcm := w.readframes(800):
            if timed:
                time.sleep(max(0, zero+(stream.samples+len(pcm)//2)/8000-time.perf_counter()))
            stream.feed(pcm, i)
            i += 1
        stream.finish()
    for suffix,rows in [("_events.jsonl",events),("_raw.jsonl",raw)]:
        output(suffix).write_text("".join(json.dumps(r,ensure_ascii=False)+"\n" for r in rows),encoding="utf8")
    output(".srt").write_text(srt(events),encoding="utf8")
    return events

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("wav",nargs="?",type=Path,default=ROOT/"results/QPSK_recovered.wav")
    p.add_argument("--session",default="UW05_QPSK")
    p.add_argument("--out",type=Path,default=ROOT/"live")
    p.add_argument("--play",action="store_true")
    args=p.parse_args()
    if not args.session or any(c not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-" for c in args.session):
        p.error("Use letters, digits, _ or - in session ID")
    print("加载本地识别模型……",flush=True)
    transcribe(load_model(),args.wav,args.out,args.session,args.play)
    print("字幕和原始转写已保存至",args.out)

