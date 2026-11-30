"""Hires helper for Soulbond (mkxp-z "Hires" mode).

mkxp-z draws a graphic from Hires/Graphics/<Type>/<name>.png (exactly 2x) in place
of Graphics/<Type>/<name>.png. The game, the RMXP editor and the scripts keep using
the normal file (its size decides the layout), so every hires graphic needs both.

You draw only the 2x file; this tool makes the normal one.

    python hires_tool.py make     [project]   Hires/Graphics -> Graphics (half size)
    python hires_tool.py check    [project]   report problems and what is done
    python hires_tool.py template <Graphics/Type/name.png> [project]
                                              2x starting point (pixel-exact
                                              nearest upscale) of an existing
                                              graphic, also from the RTP

project defaults to the folder above this tool (Soulbond_mkxp/Tools -> Soulbond_mkxp).
"make" never touches a normal file that is newer than its 2x file, and backs up every
file it replaces to Tools/hires_backup/<time>/. Only plain Python, no extra modules.
"""
import os, re, sys, time, zlib, struct, shutil

FACTOR = 2


# ---------------------------------------------------------------- PNG reading
def read_png(path):
    """-> (w, h, rgba bytearray). 8-bit (and 1/2/4-bit grey/palette), not interlaced."""
    with open(path, 'rb') as f:
        data = f.read()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('not a PNG')
    pos = 8
    idat = []
    plte = trns = None
    w = h = depth = ctype = inter = None
    while pos < len(data):
        n, typ = struct.unpack('>I4s', data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if typ == b'IHDR':
            w, h, depth, ctype, _, _, inter = struct.unpack('>IIBBBBB', body)
        elif typ == b'PLTE':
            plte = body
        elif typ == b'tRNS':
            trns = body
        elif typ == b'IDAT':
            idat.append(body)
        elif typ == b'IEND':
            break
    if inter:
        raise ValueError('interlaced PNG (save it without interlacing)')
    if depth == 16:
        raise ValueError('16-bit PNG (save it as 8-bit)')
    chans = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    bpp = max(1, chans * depth // 8)
    stride = (w * chans * depth + 7) // 8
    raw = zlib.decompress(b''.join(idat))
    rows = []
    prev = bytearray(stride)
    i = 0
    for _ in range(h):
        ft = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        if ft == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((a + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        rows.append(line)
        prev = line
    out = bytearray(w * h * 4)
    o = 0
    for line in rows:
        if depth < 8:
            per = 8 // depth
            mask = (1 << depth) - 1
            vals = [(line[x // per] >> (8 - depth * (x % per + 1))) & mask for x in range(w)]
        else:
            vals = None
        for x in range(w):
            if ctype == 6:
                out[o:o + 4] = line[x * 4:x * 4 + 4]
            elif ctype == 2:
                r, g, b = line[x * 3:x * 3 + 3]
                a = 255
                if trns and len(trns) >= 6 and (r, g, b) == struct.unpack('>HHH', trns[:6]):
                    a = 0
                out[o:o + 4] = bytes((r, g, b, a))
            elif ctype == 3:
                k = vals[x] if vals else line[x]
                r, g, b = plte[k * 3:k * 3 + 3]
                a = trns[k] if trns and k < len(trns) else 255
                out[o:o + 4] = bytes((r, g, b, a))
            elif ctype == 0:
                v = vals[x] * 255 // ((1 << depth) - 1) if vals else line[x]
                out[o:o + 4] = bytes((v, v, v, 255))
            elif ctype == 4:
                v, a = line[x * 2:x * 2 + 2]
                out[o:o + 4] = bytes((v, v, v, a))
            o += 4
    return w, h, out


def write_png(path, w, h, rgba):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += rgba[y * w * 4:(y + 1) * w * 4]

    def chunk(t, b):
        return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b) & 0xffffffff)
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(bytes(raw), 9)) + chunk(b'IEND', b''))


# ---------------------------------------------------------------- scaling
def downscale(w, h, src):
    """2x2 box average with premultiplied alpha (no dark fringes)."""
    nw, nh = w // FACTOR, h // FACTOR
    out = bytearray(nw * nh * 4)
    n = FACTOR * FACTOR
    for y in range(nh):
        for x in range(nw):
            r = g = b = a = 0
            for dy in range(FACTOR):
                i = ((y * FACTOR + dy) * w + x * FACTOR) * 4
                for dx in range(FACTOR):
                    pa = src[i + 3]
                    r += src[i] * pa
                    g += src[i + 1] * pa
                    b += src[i + 2] * pa
                    a += pa
                    i += 4
            o = (y * nw + x) * 4
            if a:
                out[o] = (r + a // 2) // a
                out[o + 1] = (g + a // 2) // a
                out[o + 2] = (b + a // 2) // a
                out[o + 3] = (a + n // 2) // n
    return nw, nh, out


def upscale(w, h, src):
    nw, nh = w * FACTOR, h * FACTOR
    out = bytearray(nw * nh * 4)
    for y in range(nh):
        sy = y // FACTOR
        row = bytearray()
        for x in range(w):
            row += src[(sy * w + x) * 4:(sy * w + x) * 4 + 4] * FACTOR
        out[y * nw * 4:(y + 1) * nw * 4] = row
    return nw, nh, out


def same_pixels(a, b):
    """Equal, ignoring the colour of fully transparent pixels (invisible)."""
    if len(a) != len(b):
        return False
    if a == b:
        return True
    for i in range(0, len(a), 4):
        if a[i + 3] != b[i + 3] or (a[i + 3] and a[i:i + 3] != b[i:i + 3]):
            return False
    return True


def png_size(path):
    with open(path, 'rb') as f:
        b = f.read(24)
    return struct.unpack('>II', b[16:24])


# ---------------------------------------------------------------- project
def rtp_folders(project):
    try:
        text = open(os.path.join(project, 'mkxp.json'), encoding='utf-8').read()
    except OSError:
        return []
    text = '\n'.join(l for l in text.splitlines() if not l.strip().startswith('//'))
    m = re.search(r'"RTP"\s*:\s*\[(.*?)\]', text, re.S)
    return re.findall(r'"([^"]+)"', m.group(1)) if m else []


def hires_files(project):
    base = os.path.join(project, 'Hires')
    for root, _, files in os.walk(os.path.join(base, 'Graphics')):
        for f in sorted(files):
            if f.lower().endswith('.png'):
                p = os.path.join(root, f)
                yield p, os.path.relpath(p, base)


def cmd_make(project):
    stamp = time.strftime('%Y%m%d-%H%M%S')
    backup = os.path.join(project, 'Tools', 'hires_backup', stamp)
    made = skipped = errors = 0
    for hp, rel in hires_files(project):
        np_ = os.path.join(project, rel)
        try:
            if os.path.exists(np_) and os.path.getmtime(np_) >= os.path.getmtime(hp):
                skipped += 1
                continue
            w, h, px = read_png(hp)
            if w % FACTOR or h % FACTOR:
                print('ERROR  %s: %dx%d is not divisible by %d' % (rel, w, h, FACTOR))
                errors += 1
                continue
            nw, nh, small = downscale(w, h, px)
            if os.path.exists(np_):
                ow, oh, old = read_png(np_)
                if (ow, oh) == (nw, nh) and same_pixels(old, small):
                    os.utime(np_, None)   # same pixels: nothing to do
                    skipped += 1
                    continue
                dst = os.path.join(backup, rel)
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copy2(np_, dst)
                print('UPDATE %s  %dx%d -> %dx%d (old file backed up)' % (rel, w, h, nw, nh))
            else:
                print('NEW    %s  %dx%d -> %dx%d' % (rel, w, h, nw, nh))
            write_png(np_, nw, nh, small)
            made += 1
        except Exception as e:
            print('ERROR  %s: %s' % (rel, e))
            errors += 1
    print('\n%d made, %d already up to date, %d errors' % (made, skipped, errors))
    if made and os.path.isdir(backup):
        print('backups: ' + backup)
    return errors == 0


def cmd_check(project):
    ok = True
    count = {}
    for hp, rel in hires_files(project):
        typ = rel.split(os.sep)[1] if len(rel.split(os.sep)) > 2 else '?'
        count[typ] = count.get(typ, 0) + 1
        w, h = png_size(hp)
        np_ = os.path.join(project, rel)
        if w % FACTOR or h % FACTOR:
            print('PROBLEM %s: %dx%d is not divisible by %d' % (rel, w, h, FACTOR)); ok = False
        elif not os.path.exists(np_):
            print('MISSING %s: no normal file yet -> run make' % rel); ok = False
        else:
            nw, nh = png_size(np_)
            if (nw * FACTOR, nh * FACTOR) != (w, h):
                print('PROBLEM %s: 2x is %dx%d, normal is %dx%d (must be exactly %dx%d)'
                      % (rel, w, h, nw, nh, w // FACTOR, h // FACTOR)); ok = False
            elif os.path.getmtime(hp) > os.path.getmtime(np_) + 1:
                print('OLD     %s: 2x file is newer -> run make' % rel); ok = False
    print('2x graphics: ' + (', '.join('%s %d' % kv for kv in sorted(count.items())) or 'none'))
    print('everything fine' if ok else 'see the lines above')
    return ok


def cmd_template(project, rel):
    rel = rel.replace('/', os.sep)
    if not rel.lower().endswith('.png'):
        rel += '.png'
    src = None
    for base in [project] + rtp_folders(project):
        p = os.path.join(base, rel)
        if os.path.exists(p):
            src = p
            break
    if src is None:
        print('not found in the project or the RTP: ' + rel)
        return False
    dst = os.path.join(project, 'Hires', rel)
    if os.path.exists(dst):
        print('already exists, not overwritten: ' + dst)
        return False
    w, h, px = read_png(src)
    nw, nh, big = upscale(w, h, px)
    write_png(dst, nw, nh, big)
    print('2x template %dx%d -> %s' % (nw, nh, dst))
    return True


def main():
    args = sys.argv[1:]
    if not args or args[0] not in ('make', 'check', 'template'):
        print(__doc__)
        return 1
    here = os.path.dirname(os.path.abspath(__file__))
    if args[0] == 'template':
        if len(args) < 2:
            print(__doc__); return 1
        project = args[2] if len(args) > 2 else os.path.dirname(here)
        return 0 if cmd_template(project, args[1]) else 1
    project = args[1] if len(args) > 1 else os.path.dirname(here)
    if not os.path.isdir(os.path.join(project, 'Graphics')):
        print('no Graphics folder in ' + project)
        return 1
    return 0 if (cmd_make if args[0] == 'make' else cmd_check)(project) else 1


if __name__ == '__main__':
    sys.exit(main())
