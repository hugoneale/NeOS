#!/usr/bin/env python3
"""Writes build/jsgen.p: the names and the table of built-in objects of the browser's JavaScript, from tools/js_lib.txt and from the names
(JA_...) that the engine's sources use. A program has no data of its own, so both are numbers that functions put in place.
usage: tools/genjs.py > build/jsgen.p     (tools/build_progs.sh; tests/test_js.py makes another one, for the engine without a page)"""
import os, re, struct, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SRC = os.environ.get('JSSRC', 'apps'); EXT = os.environ.get('JSEXT', '.p'); LIB = os.environ.get('JSLIB', 'tools/js_lib.txt')
FILES = [f for f in ('jsread', 'jsmake', 'jsrun', 'jsbig', 'jslib', 'jstext', 'jsre', 'jsdate', 'jsdom', 'webjs') + tuple(os.environ.get('JSMORE', 'webwin webdev webav').split()) if os.path.exists('%s/%s%s' % (SRC, f, EXT))]
src = '\n'.join(open('%s/%s%s' % (SRC, f, EXT)).read() for f in FILES)
KW = '''break case catch class const continue debugger default delete do else export extends finally for function if import in instanceof new
return super switch this throw try typeof var void while with null true false enum'''.split()
CTX = 'let static async await of get set yield'.split()
TEXT = {'use_strict': 'use strict', 'new_target': 'new.target', 'home': '\x02home', 'zero': '0', 'proto': '__proto__', 'anonymous': '<anonymous>', 'bad': '',
        'msg_colon': ': ', 'msg_at': '\n    at ', 'msg_object': '#<Object>', 'msg_noprim': 'Cannot convert object to primitive value',
        'msg_symnum': 'Cannot convert a Symbol value to a number', 'msg_symstr': 'Cannot convert a Symbol value to a string',
        'msg_toobj': 'Cannot convert undefined or null to object', 'msg_tdz': 'Cannot access a variable before initialization',
        'msg_noread': 'Cannot read properties of ', 'msg_reading': " (reading '", 'msg_quote': "')", 'msg_noset': 'Cannot set properties of ', 'msg_setting': " (setting '",
        'msg_badlen': 'Invalid array length', 'msg_deep': 'Maximum call stack size exceeded', 'msg_notfn': ' is not a function', 'msg_class': 'Class constructor ',
        'msg_nonew': " cannot be invoked without 'new'", 'msg_notctor': ' is not a constructor', 'msg_notiter': ' is not iterable', 'msg_itres': 'Iterator result ',
        'msg_notobj': ' is not an object', 'msg_cycle': 'Chaining cycle detected for promise #<Promise>', 'msg_notgen': ' is not a generator', 'msg_running': 'Generator is already running',
        'msg_extends': 'Class extends value ', 'msg_instof': "Right-hand side of 'instanceof' is not callable", 'msg_undef': ' is not defined', 'msg_const': 'Assignment to constant variable.',
        'msg_nosuper': "Must call super constructor in derived class before accessing 'this' or returning from derived constructor", 'msg_in': "Cannot use 'in' operator to search for a key in ",
        'msg_noimport': 'import() is not supported', 'msg_revoked': 'Cannot perform an operation on a proxy that has been revoked', 'msg_trapset': "'set' on proxy: trap returned falsish for property '",
        'msg_json': 'Unexpected token in JSON at position ', 'msg_jsonend': 'Unexpected end of JSON input', 'msg_circular': 'Converting circular structure to JSON', 'msg_redefine': 'Cannot redefine property: ',
        'msg_desc': 'Property description must be an object', 'msg_reduce': 'Reduce of empty array with no initial value', 'msg_radix': 'toString() radix must be between 2 and 36',
        'msg_digits': 'Invalid number of digits', 'msg_count': 'Invalid count value: ', 'msg_uri': 'URI malformed', 'msg_date': 'Invalid time value', 'msg_regex': 'Invalid regular expression: ',
        'msg_syntax': 'Unexpected token or end of the script, line ', 'msg_toobig': 'The script is too large', 'msg_protoarg': 'Object prototype may only be an Object or null', 'msg_newp': "Constructor requires 'new'",
        'msg_badthis': 'Method called on an incompatible receiver', 'msg_anyrej': 'All promises were rejected', 'msg_bracket': '[object ', 'msg_native': '() { [native code] }', 'msg_fn': 'function ',
        'msg_symopen': 'Symbol(', 'msg_async': 'async ', 'msg_cls': 'class ', 'msg_empty': ' { }', 'msg_eval': 'The text of a function cannot be read', 'comma': ',', 'space': ' ', 'minus': '-', 'invaliddate': 'Invalid Date', 'dollar': '$',
        'Symbol_dot': 'Symbol.', 'rbracket': ']', 'rparen': ')', 'colon': ':', 'spreadable': '@@spreadable', 'fnhead': '(function anonymous(', 'fnbody': '\n) {\n', 'fntail': '\n})', 'msg_get': 'get ', 'msg_set': 'set ', 'msg_bound': 'bound ',
        'msg_cyclic': 'Cyclic __proto__ value', 'msg_closed': 'Cannot define property, object is not extensible: ', 'msg_frozen': 'Cannot change a frozen array', 'msg_index': 'Invalid index', 'msg_noclone': 'The object could not be cloned.',
        'msg_needg': 'String.prototype.matchAll and replaceAll need a global RegExp', 'msg_noregex': 'First argument must not be a regular expression', 'msg_badcode': 'Invalid code point ',
        're_props': 'LL,LetterL,AlphabeticL,AlphaL,LuU,Uppercase_LetterU,UppercaseU,Lll,Lowercase_Letterl,Lowercasel,NN,NumberN,Ndd,Decimal_Numberd,PP,PunctuationP,SS,SymbolS,ScS,Currency_SymbolS,ZZ,SeparatorZ,ZsZ,White_SpaceZ,MM,MarkM,MnM,McM,MeM,Nonspacing_MarkM,Enclosing_MarkM,Spacing_MarkM,LtU,LmL,LoL,PcP,PdP,PsP,PeP,PiP,PfP,PoP,SkS,SmS,SoS,NlN,NoN,Math_SymbolS,Other_LetterL,Modifier_LetterL,ID_StartL,XID_StartL,ID_ContinueI,XID_ContinueI,RGI_EmojiE,ZlZ,ZpZ,ControlC,FormatC,Connector_PunctuationP,Dash_PunctuationP,Close_PunctuationP,Final_PunctuationP,Initial_PunctuationP,Open_PunctuationP,Other_PunctuationP,CcC,CfC,CC,EmojiE,Emoji_PresentationE,Extended_PictographicE,Latina,Latna,Greekg,Cyrillicc,Hanh,Hiraganai,Katakanak,Hanguln,Arabicr,Hebrewb',
        'GMT': 'GMT', 'gmtlong': ' GMT+0000 (Coordinated Universal Time)', 'daynames': 'SunMonTueWedThuFriSat', 'monthnames': 'JanFebMarAprMayJunJulAugSepOctNovDec',
        'daylong': 'Sunday,Monday,Tuesday,Wednesday,Thursday,Friday,Saturday', 'monthlong': 'January,February,March,April,May,June,July,August,September,October,November,December', 'two_digit': '2-digit',
        'typednames': 'Int8Array,Uint8Array,Uint8ClampedArray,Int16Array,Uint16Array,Int32Array,Uint32Array,Float32Array,Float64Array,BigInt64Array,BigUint64Array', 'uncaught': 'Uncaught ', 'dead': 'stopped ',
        'msg_readonly': 'Cannot assign to read only property \'', 'msg_getonly': 'Cannot set property ', 'msg_nonewp': 'Cannot add property ', 'msg_nodel': 'Cannot delete property \'', 'msg_noext': ', object is not extensible',
        'msg_of': ' of ', 'msg_ofobj': "' of object '", 'msg_ofdel': "' of ", 'msg_array': '[object Array]', 'msg_only': ' which has only a getter', 'msg_tick': "'",
        'msg_bignum': 'Cannot convert a BigInt value to a number', 'msg_bigmix': 'Cannot mix BigInt and other types, use explicit conversions', 'msg_bigushr': 'BigInts have no unsigned right shift, use >> instead',
        'msg_bigbig': 'Maximum BigInt size exceeded', 'msg_bigzero': 'Division by zero', 'msg_bigexp': 'Exponent must be non-negative', 'msg_tobig': 'Cannot convert ', 'msg_toabig': ' to a BigInt',
        'msg_thenum': 'The number ', 'msg_nobig': ' cannot be converted to a BigInt because it is not an integer', 'msg_bigjson': 'Do not know how to serialize a BigInt',
        'mod_meta': 'µµm', 'mod_import': 'µµi', 'mod_default': 'µµd', 'mod_all': 'µµa', 'mod_row': ':()=>', 'mod_end': '}}})',
        'mod_head': '(function*(µµx,µµa,µµm,µµi){"use strict";µµx(µµe());yield;', 'mod_wait': '(async function*(µµx,µµa,µµm,µµi){"use strict";µµx(µµe());yield;',
        'mod_tail': '\nfunction µµe(){return{', 'slash': '/', 'star': '*', 'text_node': '#text', 'comment_node': '#comment', 'doctype_node': '#doctype', 'fragment_node': '#fragment', 'reempty': '(?:)', 'linebreak': '\n'}
if os.path.exists(os.path.join(os.path.dirname(LIB), 'js_text.txt')):
    for l in open(os.path.join(os.path.dirname(LIB), 'js_text.txt')):
        if '\t' in l: k, v = l.rstrip('\n').split('\t', 1); TEXT[k] = v.replace('\\n', '\n')
names = {k: i + 1 for i, k in enumerate(KW + CTX)}; order = list(KW + CTX)
def atom(t):
    if t not in names: order.append(t); names[t] = len(order)
    return names[t]
used = sorted(set(re.findall(r'\bJA_(\w+)', src)) - {'COUNT'})
ja = {u: atom(TEXT.get(u, u)) for u in used}
SYM = {'isConcatSpreadable': 'JR_SYMSPREAD', 'unscopables': 'JR_SYMUNSCOP', 'match': 'JR_SYMMATCH', 'matchAll': 'JR_SYMMATCHA', 'replace': 'JR_SYMREPL', 'search': 'JR_SYMSEARCH', 'split': 'JR_SYMSPLIT', 'dispose': 'JR_SYMDISP', 'asyncDispose': 'JR_SYMDISPA', 'iterator': 'JR_SYMITER', 'asyncIterator': 'JR_SYMAITER', 'hasInstance': 'JR_SYMHAS', 'toStringTag': 'JR_SYMTAG', 'toPrimitive': 'JR_SYMPRIM', 'species': 'JR_SYMSPEC'}
roots = {m[1]: int(m[2]) for m in re.finditer(r'^const (JR_\w+) (\d+)', src, re.M)}
fns, table = {}, []
def fn(f):
    if f not in fns: fns[f] = len(fns) + 1
    return fns[f]
for f in ('jl_resolver', 'jl_rejecter', 'jl_defctor'): fn(f)
for x in sorted(set(re.findall(r'\bJL_(\w+)', src))): fn('jl_' + x)
def num(v):
    if v == 'nan': return 0x7FF8000000000000
    f = float(v); b = struct.unpack('<Q', struct.pack('<d', f))[0]
    if f == int(f) if abs(f) < 1e300 else False:
        if abs(f) < 2 ** 47: return 0xFFF8000000000000 | (int(f) & 0xffffffffffff)
    return b
def name(n): return 0x8000 | roots[SYM[n[1:]]] if n.startswith('@') else atom(n)
def row(op, nm=0, f=0, ln=0, a=0, b=0): table.append(op | nm << 4 | f << 20 | ln << 34 | a << 40 | b << 48)
for lib in [LIB] + os.environ.get('JSLIBS', 'tools/js_page.txt').split():
    for l in open(lib):
        w = l.split()
        if not w or w[0].startswith('#'): continue
        k = w[0]
        if k == 'ctor' and len(w) == 6: row(1, name(w[1]), fn(w[5]), int(w[4]), roots.get(w[2], 0), roots.get(w[3], 0))
        elif k == 'obj' and len(w) == 2: row(2, name(w[1]))
        elif k == 'proto' and len(w) == 1: row(3)
        elif k == 'static' and len(w) == 1: row(4)
        elif k == 'on' and len(w) == 2: row(5, a=roots[w[1]])
        elif k == 'get' and len(w) == 3 and not w[1].isdigit(): row(7, name(w[1]), fn(w[2]))
        elif k == 'set' and len(w) == 3 and not w[1].isdigit(): row(8, name(w[1]), fn(w[2]))
        elif k == 'num' and len(w) == 3: row(9, name(w[1])); table.append(num(w[2]))
        elif k == 'same' and len(w) == 3: row(10, name(w[1]), name(w[2]))
        elif k == 'str': row(11, name(w[1]), atom('' if w[2] == '-' else ' '.join(w[2:])))
        elif k == 'sym': row(12, atom(w[1]), a=roots[SYM[w[1]]])
        elif len(w) == 3: row(6, name(k), fn(w[2]), int(w[1]))
        else: sys.exit('%s: %s' % (lib, l))
out = ['; apps/jsgen.p: made by tools/genjs.py from tools/js_lib.txt and the engine\'s sources. Do not edit.']
for i, k in enumerate(KW + CTX): out.append('const JKW_%s %d' % (k, i + 1))
out += ['const JKW_RESERVED %d' % len(KW), 'const JA_COUNT %d' % len(order)]
for u in used: out.append('const JA_%s %d' % (u, ja[u]))
for f, i in fns.items():
    if ':' not in f: out.append('const JL_%s %d' % (f[3:], i))
text = b''.join(bytes([len(t.encode()) & 255, len(t.encode()) >> 8]) + t.encode() for t in order)
text += bytes(-len(text) % 8); words = struct.unpack('<%dQ' % (len(text) // 8), text)
out += ['static JTT %d' % max(len(text), len(table) * 8), '']
def fill(nm, ws):
    for p in range(0, len(ws), 256):
        out.append('fn %s_%d' % (nm, p // 256)); out.append('  t = static JTT')
        for i, w in enumerate(ws[p:p + 256]): out.append('  t.u64[%d] = 0x%x' % (p + i, w))
        out.append('endfn\n')
    out.append('fn %s -> i64' % nm); out.extend('  %s_%d()' % (nm, p // 256) for p in range(0, len(ws), 256)); out.extend(['  ret %d' % len(ws), 'endfn\n'])
fill('jt_names', words); fill('jt_table', table)
def tree(lo, hi, d):
    if hi - lo == 1:
        f = byid[lo]; g, _, x = f.partition(':')
        out.append('  ' * d + ('ret %s(%s, t, a, n)' % (g, x) if x else 'ret %s(t, a, n)' % g)); return
    m = (lo + hi) // 2
    out.append('  ' * d + 'if i < %d' % m); tree(lo, m, d + 1); out.append('  ' * d + 'end'); tree(m, hi, d)
byid = {i: f for f, i in fns.items()}; n = len(fns)
for p in range(1, n + 1, 64):
    out.append('fn jl_call_%d i:i64 t:i64 a:i64 n:i64 -> i64' % (p // 64)); tree(p, min(p + 64, n + 1), 1); out.append('endfn\n')
out.append('; the built-in function with number i')
out.append('fn jl_call i:i64 t:i64 a:i64 n:i64 -> i64')
for p in range(1, n + 1, 64): out += ['  if i < %d' % min(p + 64, n + 1), '    ret jl_call_%d(i, t, a, n)' % (p // 64), '  end']
out += ['  ret 0', 'endfn']
PAGE = [p for p in ('%s/page%d.js' % (SRC, i) for i in (1, 2, 3, 4, 5)) if os.path.exists(p)]
if PAGE and os.environ.get('JSPAGE', '1') == '1':
    js = ''.join(open(p).read() for p in PAGE); lines = [l.strip() for l in js.split('\n')]
    js = '\n'.join(l for l in lines if l and not l.startswith('//')).encode() + b'\n'
    # packed: a byte with how many plain bytes (high half) and how many repeated ones less four (low half), 15 in either: more in the bytes after
    z, i, lit, last = bytearray(), 0, 0, {}
    def more(v):
        while v >= 255: z.append(255); v -= 255
        z.append(v)
    def put(p, e, d, m):
        n = e - p; z.append(min(n, 15) << 4 | min(m, 15))
        if n >= 15: more(n - 15)
        z.extend(js[p:e])
        if d:
            z.extend(d.to_bytes(2, 'little'))
            if m >= 15: more(m - 15)
    while i < len(js) - 4:
        k = js[i:i + 4]; b, d = 0, 0
        for c in reversed(last.get(k, [])[-64:]):
            if i - c > 65535: break
            m = 4
            while i + m < len(js) and js[c + m] == js[i + m]: m += 1
            if m > b: b, d = m, i - c
        if b >= 4:
            put(lit, i, d, b - 4)
            for q in range(i, min(i + b, len(js) - 4)): last.setdefault(js[q:q + 4], []).append(q)
            i += b; lit = i
        else: last.setdefault(k, []).append(i); i += 1
    put(lit, len(js), 0, 0)
    n = len(z); z += bytes(-n % 8); w = struct.unpack('<%dQ' % (len(z) // 8), z)
    out.append('static JTZ %d' % (len(z) + 8))
    for p in range(0, len(w), 256):
        out.append('fn jt_page_%d' % (p // 256)); out.append('  t = static JTZ')
        for i, v in enumerate(w[p:p + 256]): out.append('  t.u64[%d] = 0x%x' % (p + i, v))
        out.append('endfn\n')
    out.append('; the text of apps/page1.js to page4.js in JSB. Returns how many bytes')
    out.append('fn jt_page -> i64'); out.extend('  jt_page_%d()' % (p // 256) for p in range(0, len(w), 256))
    out.append("""  t = static JTZ
  s = static JSB
  i = 0
  k = 0
  while i < %d
    c = t[i]
    i += 1
    n = c >> 4
    if n == 15
      loop
        d = t[i]
        i += 1
        n += d
        if d != 255
          break
        end
      end
    end
    for j 0 n
      s[k + j] = t[i + j]
    end
    i += n
    k += n
    if i >= %d
      break
    end
    q = k - (t[i] | (t[i + 1] << 8))
    i += 2
    n = c & 15
    if n == 15
      loop
        d = t[i]
        i += 1
        n += d
        if d != 255
          break
        end
      end
    end
    n += 4
    for j 0 n
      s[k + j] = s[q + j]
    end
    k += n
  end
  ret k
endfn
""" % (n, n))
    sys.stderr.write('page scripts: %d bytes, packed %d\n' % (len(js), n))
print('\n'.join(out))
