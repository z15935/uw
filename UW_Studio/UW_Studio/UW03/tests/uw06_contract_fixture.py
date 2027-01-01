"""Test MATLAB against a local UW06 API contract stub; never opens speakers.

This is NOT member 06's receiver application. It records status-only requests.
"""
import argparse
import json
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--matlab', required=True)
    parser.add_argument('--project', required=True)
    parser.add_argument('--out', required=True)
    args = parser.parse_args()
    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    records = []
    redirects = []

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def reply(self, code, value, location=None):
            payload = json.dumps(value, ensure_ascii=False).encode('utf-8')
            self.send_response(code)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Content-Length', str(len(payload)))
            if location:
                self.send_header('Location', location)
            self.end_headers()
            self.wfile.write(payload)

        def do_GET(self):
            parsed = urlsplit(self.path)
            sid = parse_qs(parsed.query).get('sid', [''])[0]
            if parsed.path == '/redirect-target':
                redirects.append(self.path)
                self.reply(200, {'unexpected': True})
            elif sid == 'REJECT':
                self.reply(400, {'error': '测试拒绝消息'})
            elif sid == 'REDIRECT':
                self.reply(302, {'error': 'redirect disabled test'},
                           f'http://127.0.0.1:{self.server.server_port}/redirect-target')
            else:
                self.reply(200, {'mock': True, 'statusEvents': len(records),
                                 'lastSid': records[-1]['sid'] if records else ''})

        def do_POST(self):
            raw = self.rfile.read(int(self.headers.get('Content-Length', '0')))
            message = json.loads(raw.decode('utf-8'))
            assert self.path == '/event'
            assert 'application/json' in self.headers.get('Content-Type', '')
            assert message['type'] == 'status' and isinstance(message['fields'], dict)
            records.append(message)
            self.reply(200, {'ok': True, 'mock': True})

    server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    project = Path(args.project).resolve().as_posix().replace("'", "''")
    output = out.as_posix().replace("'", "''")
    expression = (f"cd('{project}'); addpath('tests'); "
                  f"test_uw06_adapter({server.server_port},'{output}');")
    try:
        run = subprocess.run([args.matlab, '-batch', expression], capture_output=True,
                             timeout=120)
    finally:
        server.shutdown()
        server.server_close()
    (out / 'matlab_stdout.log').write_bytes(run.stdout + run.stderr)
    (out / 'captured_status_messages.json').write_text(
        json.dumps(records, ensure_ascii=False, indent=2), encoding='utf-8')
    if run.returncode:
        print((run.stdout + run.stderr).decode('utf-8', errors='replace'))
        raise SystemExit(run.returncode)
    assert len(records) == 4 and not redirects
    assert all(m['sid'] == '本机测试_RX01' for m in records)
    assert records[0]['fields']['识曲结果'] == '未知曲目'
    assert '不得发布候选曲名' not in json.dumps(records[0], ensure_ascii=False)
    assert records[1]['fields']['识曲结果'] == 'local_test_fixture'
    assert '非水池实测' in records[2]['fields']['03信道来源']
    assert records[3]['fields']['03输入参考SNR_dB'] == 'Inf'
    print('PASS: Python stub verified four UTF-8 status messages; no redirects or audio.')


if __name__ == '__main__':
    main()
