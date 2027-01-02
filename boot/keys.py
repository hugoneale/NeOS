"""The keyboard layouts of NeOS: what is printed on the keys. boot/gentexts.py turns them into the tables that shell/fkeys.p reads
(docs/KEYS.md). Each layout has four rows of keys, each row what the keys give alone, with Shift and with AltGr (and, where it
differs, with both). The words are apart by spaces; _ stands for nothing, and d before an accent for a key that waits for the
letter the accent goes on. The underscore itself is written US."""
import struct, unicodedata

# the keys of each row, as scan codes of set 1. The key right of the left Shift, 0x56, is missing on American keyboards
ROWS = [[0x29, *range(2, 14)], list(range(0x10, 0x1c)), [*range(0x1e, 0x29), 0x2b], [0x56, *range(0x2c, 0x36)]]
Q, A, Z = 'q w e r t y u i o p', 'a s d f g h j k l', 'z x c v b n m'
def up(s): return s.upper()
N = '1 2 3 4 5 6 7 8 9 0'
NORDIC = '_ _ @ £ $ _ _ { [ ] }'

LAYOUTS = [
 ('US', None),
 ('UK', [
  [f'` {N} - =', '¬ ! " £ $ % ^ & * ( ) US +', '¦ _ _ _ €'],
  [f'{Q} [ ]', up(Q) + ' { }', '_ _ é _ _ _ ú í ó', '_ _ É _ _ _ Ú Í Ó'],
  [f"{A} ; ' #", up(A) + ' : @ ~', 'á', 'Á'],
  [f'\\ {Z} , . /', f'| {up(Z)} < > ?']]),
 ('German', [
  [f'd^ {N} ß d´', '° ! " § $ % & / ( ) = ? d`', '_ _ ² ³ _ _ _ { [ ] } \\'],
  ['q w e r t z u i o p ü +', 'Q W E R T Z U I O P Ü *', '@ _ € _ _ _ _ _ _ _ _ ~'],
  [f'{A} ö ä #', up(A) + " Ö Ä '"],
  ['< y x c v b n m , . -', '> Y X C V B N M ; : US', '| _ _ _ _ _ _ µ']]),
 ('French', [
  ['² & é " \' ( - è US ç à ) =', f'_ {N} ° +', '_ _ d~ # { [ | d` \\ _ @ ] }'],
  ['a z e r t y u i o p d^ $', 'A Z E R T Y U I O P d¨ £', '_ _ € _ _ _ _ _ _ _ _ ¤'],
  ['q s d f g h j k l m ù *', 'Q S D F G H J K L M % µ'],
  ['< w x c v b n , ; : !', '> W X C V B N ? . / §']]),
 ('Spanish', [
  [f"º {N} ' ¡", 'ª ! " · $ % & / ( ) = ? ¿', '\\ | @ # d~ _ ¬'],
  [f'{Q} d` +', up(Q) + ' d^ *', '_ _ € _ _ _ _ _ _ _ [ ]'],
  [f'{A} ñ d´ ç', up(A) + ' Ñ d¨ Ç', '_ _ _ _ _ _ _ _ _ _ { }'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US']]),
 ('Italian', [
  [f"\\ {N} ' ì", '| ! " £ $ % & / ( ) = ? ^'],
  [f'{Q} è +', up(Q) + ' é *', '_ _ € _ _ _ _ _ _ _ [ ]', '_ _ _ _ _ _ _ _ _ _ { }'],
  [f'{A} ò à ù', up(A) + ' ç ° §', '_ _ _ _ _ _ _ _ _ @ #'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US']]),
 ('Portuguese', [
  [f"\\ {N} ' «", '| ! " # $ % & / ( ) = ? »', '_ _ @ £ § _ _ { [ ] }'],
  [f'{Q} + d´', up(Q) + ' * d`', '_ _ € _ _ _ _ _ _ _ d¨'],
  [f'{A} ç º d~', up(A) + ' Ç ª d^'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US']]),
 ('Swedish', [
  [f'§ {N} + d´', '½ ! " # ¤ % & / ( ) = ? d`', NORDIC + ' \\'],
  [f'{Q} å d¨', up(Q) + ' Å d^', '_ _ € _ _ _ _ _ _ _ _ d~'],
  [f"{A} ö ä '", up(A) + ' Ö Ä *'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US', '| _ _ _ _ _ _ µ']]),
 ('Norwegian', [
  [f'| {N} + \\', '§ ! " # ¤ % & / ( ) = ? d`', NORDIC + ' _ d´'],
  [f'{Q} å d¨', up(Q) + ' Å d^', '_ _ € _ _ _ _ _ _ _ _ d~'],
  [f"{A} ø æ '", up(A) + ' Ø Æ *'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US', '_ _ _ _ _ _ _ µ']]),
 ('Danish', [
  [f'½ {N} + d´', '§ ! " # ¤ % & / ( ) = ? d`', NORDIC + ' _ |'],
  [f'{Q} å d¨', up(Q) + ' Å d^', '_ _ € _ _ _ _ _ _ _ _ d~'],
  [f"{A} æ ø '", up(A) + ' Æ Ø *'],
  [f'< {Z} , . -', f'> {up(Z)} ; : US', '\\ _ _ _ _ _ _ µ']]),
]
DEAD = {'´': '\u0301', '`': '\u0300', '^': '\u0302', '¨': '\u0308', '~': '\u0303'}

def table(rows):
    """{(level, scan code): character or dead accent | 0x8000}; levels: alone, Shift, AltGr, both"""
    t = {(0, 0x39): 32, (1, 0x39): 32}
    for codes, levels in zip(ROWS, rows):
        for lv, words in enumerate(levels):
            words = words.split(); assert len(words) <= len(codes) and (lv > 1 or len(words) == len(codes)), words
            for sc, w in zip(codes, words):
                if w == '_': continue
                if w == 'US': w = '_'
                if len(w) == 2: assert w[0] == 'd' and w[1] in DEAD, w; t[lv, sc] = 0x8000 | ord(w[1])
                else: assert len(w) == 1, w; t[lv, sc] = ord(w)
    # a password is kept as the keys it is typed with (docs/KEYS.md), so there is one way only to type each sign
    signs = [v & 0x7fff for k, v in t.items() if v != 32]; assert len(signs) == len(set(signs)), sorted(map(chr, signs))
    return t

def compose():
    """accent << 24 | letter << 16 | what the two make"""
    o = []
    for a, mark in DEAD.items():
        for c in 'aeiouyncAEIOUYNC':
            x = unicodedata.normalize('NFC', c + mark)
            if len(x) == 1 and ord(x) < 0x180: o.append(ord(a) << 24 | ord(c) << 16 | ord(x))
    return o

def emit():
    def blob(name, d):
        d += bytes(-len(d) % 8)
        return ['static %s %d' % (name, len(d)), 'fn %s_fill' % name.lower(), '  b = static ' + name] + [
            '  st64 b %d 0x%x' % (i // 8, int.from_bytes(d[i:i + 8], 'little')) for i in range(0, len(d), 8)] + ['endfn']
    data, where = b'', []
    for _, rows in LAYOUTS[1:]:
        t = table(rows); where.append((len(data) // 4, len(t)))
        data += b''.join(struct.pack('<HH', lv << 8 | sc, v) for (lv, sc), v in sorted(t.items()))
    c = compose()
    o = ['; the keyboard layouts (boot/keys.py), read by shell/fkeys.p. KLS: 0 the scan code of the last key with a letter on it, + 1, 1 Shift,',
         '; 2 AltGr, 3 Ctrl, Alt or Super, 4 the layout in KLTAB, 5 the accent that waits, 6 the letter that comes next, 7 the tables are there',
         'static KLS 64', 'static KLTAB 1024', 'const KL_N %d' % len(LAYOUTS), 'const KL_NC %d' % len(c)]
    o += blob('KLD', data) + blob('KLC', struct.pack('<%dI' % len(c), *c))
    o += ['; where layout i starts in KLD, and how many keys it has << 16', 'fn kl_where i:i64 -> i64']
    for i, (a, n) in enumerate(where): o += ['  if eq i %d' % (i + 1), '    ret %d' % (n << 16 | a), '  end']
    return o + ['  ret 0', 'endfn']
