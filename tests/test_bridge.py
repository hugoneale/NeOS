#!/usr/bin/env python3
"""The bridge to an online AI service (ai/bridge.p; roadmap 5.7) as a Linux program: when it is on, what it puts before the
user, the request it writes for each of the three services, and how it reads their answers. Nothing is sent here: the shapes
of the answers are those of the services' own documentation (December 2026), not recordings, and no real key is used.
tests/test_os_bridge.py sends one from the booted system to a stand-in service.
Run: python3 tests/test_bridge.py   (PTYPE=path/to/P-Language, default ../P-Language)"""
import json, os, re, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
subprocess.run(['tools/build_bridge.sh'], check=True)
fails = 0
def ok(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    fails += 0 if cond else 1
class Out(dict):
    def __getitem__(self, k): return self.get(k, [None])[-1]
def run(*cmds):
    enc = lambda c: (c if isinstance(c, bytes) else c.encode()).replace(b'\n', b'\1').replace(b'\r', b'\2')
    p = subprocess.run(['build/bridge-test'], input=b'\n'.join(map(enc, cmds)) + b'\n', capture_output=True)
    assert p.returncode == 0, 'the test program stopped: %d on %r' % (p.returncode, cmds)
    o = Out()
    for m in re.finditer(rb'^V (\d+) (-?\d+)$|^R (\d+)\n(.*?)\n\.$', p.stdout, re.M | re.S):
        if m[1]: o.setdefault(int(m[1]), []).append(int(m[2]))
        else: o.setdefault(int(m[3]), []).append(m[4])
    return o
ON, STATE, WHY, SENT, PORT, HOST, TIN, TOUT, REQ, WORDS, TAKEN = 1, 2, 3, 4, 5, 6, 7, 8, 11, 12, 18
KEY = {1: 'test-key-ONE_1', 2: 'test-key-TWO.2', 3: 'test-key-THREE/3'}
REPORT = 'Wrench > svc_status: net "failed" 5 times\nC:\\path\ttab end'
QUACK, HERALD = 2, 5

# off, and what turns it on
o = run('o5 hello', 'h')
ok('as it comes the bridge is off: a step that needs words gets no message, and none waits', o[TAKEN] == 0 and o[ON] == 0 and o[STATE] == 0 and o[SENT] == 0)
o = run('s1', 'o5 hello', 'h')
ok('a service without a key: still off', o[TAKEN] == 0 and o[ON] == 0)
o = run('k1 ' + KEY[1], 'o5 hello', 'h')
ok('a key without a chosen service: still off', o[TAKEN] == 0 and o[ON] == 0)
o = run('k1 ' + KEY[1], 's2', 'o5 hello', 'h')
ok('a key for another service than the one chosen: still off', o[TAKEN] == 0 and o[ON] == 0)
o = run('k1 ' + KEY[1], 's1', 'k1', 'o5 hello', 'h')
ok('the key removed: off again', o[TAKEN] == 0 and o[ON] == 0)
o = run('k1 a b', 'k1 ' + 'x' * 251, 'k1 bad\r\nX-Other: 1', 'k0 x', 'k4 x', 'k1 ' + 'x' * 250)
ok('a key with a space, a line end or 251 signs is not taken, nor one for a service that is not there; 250 signs are', o[15] == 1 and o.get(15) == [0, 0, 0, 0, 0, 1])
o = run('m1 a"b', 'm1 a/b', 'm1 a b', 'm1 ' + 'x' * 61, 'm1 claude-haiku-5-5', 'M1', 'm1', 'M1', 'M2', 'M3')
ok('a model\'s name is letters, digits, dots and dashes; an empty one is NeOS\'s own again', o.get(16) == [0, 0, 0, 0, 1, 1] and o.get(17) == [b'claude-haiku-5-5', b'claude-opus-5-6', b'gpt-6.3-astra', b'gemini-3.8-flash'])

# the message and the user's answer
for s in (1, 2, 3):
    name, host = [('Claude', b'api.anthropic.com'), ('OpenAI', b'api.openai.com'), ('Google Gemini', b'generativelanguage.googleapis.com')][s - 1]
    base = ['k%d %s' % (s, KEY[s]), 's%d' % s, 'o5 ' + REPORT]
    o = run(*base, 'h', 't', 'q')
    shown = o[19].decode()
    ok(name + ': the message waits, no request exists yet, nothing counts as sent', o[TAKEN] == 1 and o[STATE] == 1 and o[REQ] == b'' and o[SENT] == 0)
    ok(name + ': what is shown is the fixed sentence and the report, and holds no key', shown.startswith('You are ') and shown.endswith('net "failed" 5 times\nC:\\path tab end') and KEY[s] not in shown)
    o = run(*base, 'y1', 'h', 'q', 'l', 'z', 'q')
    raw = o.get(REQ)[0]
    head, body = raw.split(b'\r\n\r\n', 1)
    h = head.decode().split('\r\n')
    f = dict(x.split(': ', 1) for x in h[1:])
    j = json.loads(body)
    path, kh, kv = {1: ('/v1/messages', 'x-api-key', KEY[1]), 2: ('/v1/responses', 'Authorization', 'Bearer ' + KEY[2]), 3: ('/v1beta/models/gemini-3.8-flash:generateContent', 'x-goog-api-key', KEY[3])}[s]
    ok(name + ': the request goes to its own address and port 443', o[HOST] == host and o[PORT] == 443 and f['Host'].encode() == host and h[0] == 'POST %s HTTP/1.1' % path)
    ok(name + ': the key is in the one header that service reads it from, and nowhere else', f[kh] == kv and raw.count(KEY[s].encode()) == 1)
    ok(name + ': the length is right and nothing but the five or six known headers is there', int(f['Content-Length']) == len(body) and set(f) == {'Host', kh, 'User-Agent', 'Content-Type', 'Connection', 'Content-Length'} | ({'anthropic-version'} if s == 1 else set()))
    text = {1: lambda: j['messages'][0]['content'], 2: lambda: j['input'], 3: lambda: j['contents'][0]['parts'][0]['text']}[s]()
    ok(name + ': the text sent is the text shown, to the byte', text == shown)
    ok(name + ': the body says nothing else', {1: lambda: set(j) == {'model', 'max_tokens', 'messages'} and j['model'] == 'claude-opus-5-6' and len(j['messages']) == 1,
        2: lambda: set(j) == {'model', 'input', 'store'} and j['store'] is False, 3: lambda: set(j) == {'contents'}}[s]())
    ok(name + ': asked and allowed stand in the ledger, and the count says one', o.get(20) == [21, 21] and o.get(21) == [5, 6] and o[SENT] == 1)
    ok(name + ': afterwards the request and the key in it are wiped', o[14] == 0 and o[REQ] == b'')
    o = run(*base, 'y0', 'h', 'q', 'l')
    ok(name + ': after Deny there is no request, nothing is sent, and the refusal is in the ledger', o[STATE] == 6 and o[REQ] == b'' and o[SENT] == 0 and o.get(21) == [5, 7])
o = run('y1', 'h', 'k1 x', 's1', 'y1', 'h', 'q')
ok('Allow with no message waiting does nothing', o[STATE] == 0 and o[SENT] == 0 and o[REQ] == b'')
o = run('k1 x', 's1', 'o5 one', 'o2 two', 't')
ok('while one message waits a second is not taken, and cannot change what is shown', o.get(TAKEN) == [1, 0] and o[19].endswith(b'\none'))
o = run('k1 x', 's1', 'o5 one', 'x', 'y1', 'h')
ok('a message whose circuit was stopped is withdrawn: Allow comes too late', o[STATE] == 0 and o[SENT] == 0)
o = run('k1 ' + 'k' * 250, 's1', 'o5 ' + '"' * 5000, 't', 'y1', 'h', 'q')
b = o[REQ].split(b'\r\n\r\n', 1)[1]
ok('a report of 5000 quotes with the longest key: 1200 of them are shown and sent, each escaped', o[STATE] == 2 and json.loads(b)['messages'][0]['content'].encode() == o[19] and o[19].count(b'"') == 1200)
o = run('k1 x', 's1', b'o5 a\xc3\xa9\x07b', 't')
ok('signs that are not plain text are replaced before the user sees them', o[19].endswith(b'\na?? b'))

# answers
def answer(s, status, body, chunked=False, cut=None):
    b = body if isinstance(body, bytes) else json.dumps(body).encode()
    if chunked:
        n = chunked
        b = b''.join(b'%x\r\n' % len(b[i:i + n]) + b[i:i + n] + b'\r\n' for i in range(0, len(b), n)) + b'0\r\n\r\n'
        h = b'Transfer-Encoding: Chunked\r\n'
    else: h = b'Content-Length: %d\r\n' % len(b)
    raw = b'HTTP/1.1 %d X\r\nContent-Type: application/json\r\n' % status + h + b'\r\n' + b
    return run('k%d x' % s, 's%d' % s, 'o5 r', 'y1', b'a%d ' % status + raw[:cut], 'r', 'h', 'z', 'w', 'f', 'w')
claude = dict(id='msg_1', type='message', role='assistant', model='claude-opus-5-6', content=[dict(type='thinking', thinking='', signature='abc"text":"no"'), dict(type='text', text='The network\u2019s service failed.\nIt \u201cruns\u201d again \u2014 fine.')],
              stop_reason='end_turn', usage=dict(input_tokens=71, output_tokens=23))
openai = dict(id='resp_1', object='response', status='completed', error=None, model='gpt-6.3-astra', text=dict(format=dict(type='text')),
              output=[dict(type='reasoning', summary=[]), dict(type='message', role='assistant', content=[dict(type='output_text', text='All is well.', annotations=[])])], usage=dict(input_tokens=5, output_tokens=6, total_tokens=11))
gemini = dict(candidates=[dict(content=dict(parts=[dict(text='First part, '), dict(text='second part.')], role='model'), finishReason='STOP')], usageMetadata=dict(promptTokenCount=8, candidatesTokenCount=9, totalTokenCount=17))
want = b'The network\'s service failed. It "runs" again - fine.'
o = answer(1, 200, claude)
ok('Claude\'s answer: its words, in plain signs, and both token counts', (o[WORDS], o[TIN], o[TOUT]) == (want, 71, 23))
ok('the words stay for the window that shows them until the next job starts', o.get(22) == [want, b''])
o = answer(1, 200, json.dumps(claude, ensure_ascii=False).encode())
ok('the same with its signs unescaped', o[WORDS] == want)
ok('the same in pieces of 7 and of 100 bytes', answer(1, 200, claude, 7)[WORDS] == want and answer(1, 200, claude, 100)[WORDS] == want)
o = answer(2, 200, openai)
ok('OpenAI\'s answer: its words and both token counts', (o[WORDS], o[TIN], o[TOUT]) == (b'All is well.', 5, 6))
o = answer(3, 200, gemini)
ok('Gemini\'s answer: its parts joined and both token counts', (o[WORDS], o[TIN], o[TOUT]) == (b'First part, second part.', 8, 9))
o = answer(1, 401, dict(type='error', error=dict(type='authentication_error', message='invalid x-api-key')))
ok('a refused key: no words, failed because of the status, and the service\'s reason is kept for the report', o[WORDS] == b'' and (o[STATE], o[WHY]) == (5, 5) and o[13] == b'invalid x-api-key')
ok('and a failure leaves no words to show', o.get(22) == [b'', b''])
o = answer(3, 429, dict(error=dict(code=429, message='Quota exceeded', status='RESOURCE_EXHAUSTED')))
ok('the same for Gemini\'s form of an error', o[WORDS] == b'' and o[13] == b'Quota exceeded')
o = answer(1, 200, dict(claude, content=[], stop_reason='refusal'))
ok('an answer without words: failed, and it says so', o[WORDS] == b'' and (o[STATE], o[WHY]) == (5, 6))
o = answer(1, 200, dict(claude, content=[dict(type='text', text='x' * 5000)]))
ok('an answer that is too long is cut at 1000 signs', o[WORDS] == b'x' * 1000)
full = b'HTTP/1.1 200 X\r\nContent-Type: application/json\r\nTransfer-Encoding: chunked\r\n\r\n'
bad = [b'', b'H', b'\r\n\r\n', full, full + b'ffffffffffffffff\r\n{"text":"a', full + b'5\r\n{"tex\r\nzz', b'x' * 900, full[:-30] + b'\r\n\r\n{"text":"\\u12', full[:-30] + b'\r\n\r\n{"text":"\\', full[:-30] + b'\r\n\r\n{"text":', full[:-30] + b'\r\n\r\n{"text"', full[:-30] + b'\r\n\r\n"' + b'\xf0' * 3]
r = [run('k1 x', 's1', 'o5 r', 'y1', b'a200 ' + b, 'r', 'h') for b in bad]
ok('answers that are empty, cut off or nonsense end as a failure or as what words they held; none stops the program (%d tried)' % len(bad), all(x[STATE] in (4, 5) for x in r))
n = 0
whole = json.dumps(claude).encode()
for cut in range(1, len(whole) + 90, 3):
    if answer(1, 200, claude, 40, cut)[STATE] not in (4, 5): n += 1
ok('nor does one answer cut off at every third byte', n == 0)

# what is kept
o = run('k1 ' + KEY[1], 'k3 ' + KEY[3], 'm3 gemini-x', 's3', 'p0', 'M3', 'M1', 'o5 r', 'y1', 'q')
ok('the file for the sealed drive brings the choice, the keys and the model names back', (o[9], o[10]) == (1088, 1) and o.get(17) == [b'gemini-x', b'claude-opus-5-6'] and KEY[3].encode() in o[REQ] and b'gemini-x:' in o[REQ])
o = run('k1 ' + KEY[1], 's1', 'p1', 'h')
ok('a file that is not one leaves the bridge off', o[10] == 0 and o[ON] == 0)
# the way to the service: an answer that arrives in the very moment a wait ends, together with the server's close, is not lost
r = subprocess.run(['build/https-talk-test']).returncode
ok('an answer that arrives with the close as a wait ends is read; a close without an answer ends the wait (%d)' % r, r == 0)
print('all bridge tests passed' if not fails else '%d failed' % fails)
sys.exit(1 if fails else 0)
