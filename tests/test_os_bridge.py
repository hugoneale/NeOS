#!/usr/bin/env python3
"""The bridge to an online AI service in the booted NeOS (roadmap 5.7), against a stand-in: a small HTTPS server on this
machine that answers in the form of the Claude API. No real service is reached and no real key is used.
The image is one of its own (build/neos-os-bridgetest.bin, tools/genbridgetest.py): the same system, except that the bridge goes to
the stand-in's address instead of the services' names, and trusts the authority made here for this run.
  off      a job with a step that needs words runs to its end, and the machine opens no connection
  key      typed in Settings with the mouse and keyboard; still nothing is sent
  waits    the message waits: the stand-in hears nothing until Allow
  Allow    exactly one request arrives, with the key and with the text; its answer joins the job's report
  Deny     nothing arrives
  forged   the stand-in shows a certificate from an authority NeOS does not know: refused, and the key never leaves
  restart  the choice and the key are there again, from the sealed drive
Every frame the machine sends is recorded and read at the end. Pictures: build/os-bridge-*.png.
Run: tests/test_os_bridge.py   (about 10 minutes without KVM; QEMU, openssl, numpy and Pillow needed)"""
import http.server, json, os, ssl, struct, subprocess, sys, tempfile, threading, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PW, ACC, KEY, WORDS = 'NeOS-Quantum-2026', 'hugopass123', 'stand-in-key-1234', 'The stand-in says all is well.'
DISK, KERNEL, PCAP, HOST = 'build/os-bridge-test.img', 'build/neos-os-bridgetest.bin', 'build/os-bridge-net%d.pcap', '10.0.2.2'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

# ---- two authorities, one the image knows and one it does not, and a certificate from each for the same name
tmp = tempfile.mkdtemp()
def ossl(*a): subprocess.run(['openssl', *a], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=tmp)
open(tmp + '/ext', 'w').write('subjectAltName=DNS:%s\nbasicConstraints=CA:FALSE\n' % HOST)
for n in ('good', 'forged'):
    ec = ['-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1', '-nodes']
    ossl('req', '-x509', *ec, '-days', '3', '-subj', '/CN=NeOS test authority ' + n, '-addext', 'basicConstraints=critical,CA:TRUE', '-keyout', n + '-ca.key', '-out', n + '-ca.pem')
    ossl('req', *ec, '-subj', '/CN=' + HOST, '-keyout', n + '.key', '-out', n + '.csr')
    ossl('x509', '-req', '-in', n + '.csr', '-CA', n + '-ca.pem', '-CAkey', n + '-ca.key', '-CAcreateserial', '-days', '3', '-extfile', 'ext', '-out', n + '.pem')

# ---- the stand-in
seen, conns, cert = [], [], ['good']
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def do_POST(self):
        body = self.rfile.read(int(self.headers['Content-Length']))
        seen.append((self.path, dict(self.headers), body))
        time.sleep(6)                                          # an answer takes its time
        out = json.dumps(dict(id='msg_test', type='message', role='assistant', content=[dict(type='text', text=WORDS)], stop_reason='end_turn', usage=dict(input_tokens=41, output_tokens=8))).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json'); self.send_header('Transfer-Encoding', 'chunked'); self.send_header('Connection', 'close'); self.end_headers()
        for i in range(0, len(out), 50): self.wfile.write(b'%x\r\n' % len(out[i:i + 50]) + out[i:i + 50] + b'\r\n')
        self.wfile.write(b'0\r\n\r\n'); self.close_connection = True
    def log_message(self, *a): pass
class S(http.server.ThreadingHTTPServer):
    def get_request(self):
        s, a = super().get_request(); conns.append(time.time())
        c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain('%s/%s.pem' % (tmp, cert[0]), '%s/%s.key' % (tmp, cert[0]))
        return c.wrap_socket(s, server_side=True, do_handshake_on_connect=False), a
    def handle_error(self, *a): pass
srv = S(('127.0.0.1', 0), H); PORT = srv.server_address[1]
threading.Thread(target=srv.serve_forever, daemon=True).start()

subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, BRIDGE_TEST='%s/good-ca.pem,%s,%d' % (tmp, HOST, PORT)))
subprocess.run([sys.executable, 'tools/genbridgetest.py', 'build/bridgetest.p'], check=True, env={k: v for k, v in os.environ.items() if k != 'BRIDGE_TEST'})
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
def pic(q, name):
    q.shot('build/b.ppm'); im = Image.open('build/b.ppm').convert('RGB'); im.save('build/os-bridge-%s.png' % name); os.remove('build/b.ppm')
    return np.asarray(im, dtype=np.int16)
def marks(q, m): return q.dbg().count(m)
def wait(q, m, n, t):
    end = time.time() + t
    while time.time() < end:
        if marks(q, m) >= n: return True
        time.sleep(0.5)
    return False
def click(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.6)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); time.sleep(0.2)
    time.sleep(3)
def extra(n):
    if os.path.exists(PCAP % n): os.remove(PCAP % n)
    return ['-device', 'qemu-xhci', '-device', 'usb-tablet', '-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0', '-object', 'filter-dump,id=f0,netdev=n0,file=' + PCAP % n]
def app(q, name):
    q.key('ctrl', 'spc'); time.sleep(5); q.typ(name); time.sleep(4); q.press('ret', settle=1); time.sleep(8)

q = Q(DISK, kernel=KERNEL, extra=extra(1))
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.typ(ACC); q.press('ret'); time.sleep(6)
    # off
    q.terminal()
    q.typ('circuit repair'); q.press('ret')
    check(wait(q, '<4', 1, 300), 'off: the repair job runs to its end without the words')
    check(marks(q, '<s') == 0 and not conns, 'off: no message was put together and no connection opened')
    # the service and the key, in Settings
    app(q, 'settings')
    click(q, 306, 474); click(q, 794, 711); click(q, 1091, 325)      # VEGA and agents, Online AI, Claude; the second window: 34 down and right of the first
    click(q, 1146, 389); q.typ(KEY); pic(q, 'typing'); q.press('ret'); time.sleep(5)
    on = pic(q, 'settings')
    q.key('alt', 'f4'); time.sleep(4)
    # waits
    q.terminal()
    q.typ('circuit repair'); q.press('ret')
    check(wait(q, '<s', 1, 240), 'waits: with a key there, the step that needs words puts its message before the user')
    time.sleep(15)
    check(not conns and marks(q, 'X') == 0 and marks(q, '<4') == 1, 'waits: 15 seconds later nothing has been sent and the job stands still')
    app(q, 'task'); time.sleep(10)
    pic(q, 'waits')
    # Allow
    q.key('ctrl', 'ret')
    t0 = time.time()
    check(wait(q, 'X0', 1, 60), 'Allow: the message is sent and answered (%d s, 6 of them the stand-in\'s own)' % (time.time() - t0))
    check(wait(q, '<a', 1, 60) and wait(q, '<4', 2, 240), 'Allow: the job takes the answer and runs to its end')
    check(len(seen) == 1 and len(conns) == 1, 'Allow: the stand-in got exactly one request (%d, over %d connections)' % (len(seen), len(conns)))
    if seen:
        path, h, body = seen[0]; j = json.loads(body)
        check(path == '/v1/messages' and h.get('x-api-key') == KEY and h.get('Host') == 'api.anthropic.com', 'Allow: it is a request to the Claude API, with the key typed in Settings')
        text = j['messages'][0]['content']
        check(set(j) == {'model', 'max_tokens', 'messages'} and text.startswith('You are Quack') and text.split('\n\n', 1)[1].strip() != '', 'Allow: it holds the fixed sentence and Quack\'s report, and nothing else: %r' % text.split('\n\n', 1)[-1][:80])
    time.sleep(12); pic(q, 'answered')
    # Deny
    q.terminal(); q.typ('circuit repair'); q.press('ret')
    check(wait(q, '<s', 2, 240), 'Deny: the next message waits again')
    app(q, 'task'); time.sleep(8); q.press('d', settle=1)
    check(wait(q, '<n', 1, 60) and wait(q, '<4', 3, 240), 'Deny: the job goes on without the words and ends')
    check(len(seen) == 1 and len(conns) == 1, 'Deny: nothing was sent')
    # forged
    cert[0] = 'forged'
    q.terminal(); q.typ('circuit repair'); q.press('ret')
    check(wait(q, '<s', 3, 240), 'forged: a third message waits')
    app(q, 'task'); time.sleep(8); q.key('ctrl', 'ret')
    check(wait(q, 'X3', 1, 90), 'forged: the certificate is refused')
    check(wait(q, '<4', 4, 240) and len(seen) == 1, 'forged: no request, and so no key, reached the server; the job ends without the words')
    cert[0] = 'good'
    q.terminal(); q.typ('circuit log'); q.press('ret'); time.sleep(6); pic(q, 'log')
    q.typ('restart'); q.press('ret')
    end = time.time() + 90
    while time.time() < end and q.alive(): time.sleep(1)
    check(not q.alive(), 'the system restarts when asked')
finally: q.close()
q = Q(DISK, kernel=KERNEL, extra=extra(2))
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(50); q.sign_in(ACC)
    n = len(conns)
    q.terminal(); q.typ('circuit repair'); q.press('ret')
    check(wait(q, '<s', 1, 240), 'restart: the service and the key are kept on the sealed drive; a message waits again')
    time.sleep(5); check(len(conns) == n, 'restart: and nothing is sent by itself')
    check(q.alive(), 'the system is still running')
finally: q.close()

# ---- what left the machine: to the stand-in, after an Allow, and to nobody else
def away(path):
    d = open(path, 'rb').read(); at = 24; out = {}
    while at + 16 <= len(d):
        n = struct.unpack('<I', d[at + 8:at + 12])[0]; f = d[at + 16:at + 16 + n]; at += 16 + n
        if f[6:12] != bytes.fromhex('525400123456'): continue
        et = struct.unpack('>H', f[12:14])[0]
        if et == 0x86dd and not (f[38] == 0xff or f[38:40] == b'\xfe\x80'): out['IPv6 ' + f[38:54].hex()] = 1
        if et != 0x0800: continue
        o = 14 + (f[14] & 15) * 4; dst = '.'.join(map(str, f[30:34])); port = struct.unpack('>H', f[o + 2:o + 4])[0]
        if f[23] == 6 or (f[23] == 17 and port == 53) or not (dst == '255.255.255.255' or dst.startswith('10.0.2.')): out['%s:%d' % (dst, port)] = out.get('%s:%d' % (dst, port), 0) + 1
    return out
a, b = away(PCAP % 1), away(PCAP % 2)
check(set(a) == {'%s:%d' % (HOST, PORT)} and not b, 'every connection the machine opened went to the stand-in, and none after the restart (%s; %s)' % (a, b))
raw = open(PCAP % 1, 'rb').read()
check(KEY.encode() not in raw and b'You are Quack' not in raw, 'neither the key nor the message is readable on the wire')
check(KEY.encode() not in open(DISK, 'rb').read(), 'nor is the key readable on the drive')
print('bridge in the booted system: all passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
