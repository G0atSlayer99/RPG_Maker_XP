# Generates a parchment/paper windowskin for RPG Maker XP (192x128 PNG).
# Layout (RGSS1):
#   (0,0,128,128)    background (tileable paper)
#   (128,0,64,64)    frame: 16px corners, 32px tiled edges; center holds scroll arrows
#                    up (152,16,16,8) left (144,24,8,16) right (168,24,8,16) down (152,40,16,8)
#   (128,64,32,32)   cursor (2px border kept, center stretched)
#   (160,64,32,32)   pause sign, 4 frames of 16x16
#   (128,96,64,32)   battle target arrow, 2 frames of 32x32
# Usage: pwsh -File Generate-PaperWindowskin.ps1 [-Out path.png] [-Seed n]
param(
    [string]$Out = (Join-Path $PSScriptRoot 'Paper01.png'),
    [int]$Seed = 7
)

$code = @'
using System;
using System.IO;
using System.IO.Compression;

public static class PaperSkin
{
    const int W = 192, H = 128;
    static double[] R, G, B, A;
    static int S;

    // ---- palette ----
    static readonly double[] Paper = { 239, 226, 194 };
    static readonly double[] Ink   = {  58,  36,  20 };
    static readonly double[] Burnt = { 100,  62,  30 };
    static readonly double[] Tan   = { 172, 128,  72 };
    static readonly double[] Wax   = { 150,  34,  28 };
    static readonly double[] WaxHi = { 196,  66,  48 };

    static double Clamp(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
    static int Mod(int a, int m) { int r = a % m; return r < 0 ? r + m : r; }

    static double Hash(int x, int y, int seed)
    {
        unchecked
        {
            uint h = (uint)(x * 374761393 + y * 668265263 + (seed + S * 7919) * 1442695041);
            h = (h ^ (h >> 13)) * 1274126177u;
            h ^= h >> 16;
            return (h & 0xFFFFFF) / 16777215.0;
        }
    }

    static double Smooth(double t) { return t * t * (3 - 2 * t); }

    // Value noise, periodic with (px, py) lattice cells.
    static double VNoise(double x, double y, int px, int py, int seed)
    {
        int x0 = (int)Math.Floor(x), y0 = (int)Math.Floor(y);
        double fx = Smooth(x - x0), fy = Smooth(y - y0);
        int ax = Mod(x0, px), bx = Mod(x0 + 1, px), ay = Mod(y0, py), by = Mod(y0 + 1, py);
        double a = Hash(ax, ay, seed), b = Hash(bx, ay, seed), c = Hash(ax, by, seed), d = Hash(bx, by, seed);
        return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fy;
    }

    // 1D periodic noise along an edge (period in pixels, cell size in pixels).
    static double Edge1D(double t, int period, int cell, int seed)
    {
        return VNoise(t / cell, 0.5, period / cell, 1, seed);
    }

    static void Blend(int x, int y, double[] c, double a)
    {
        if (x < 0 || y < 0 || x >= W || y >= H || a <= 0) return;
        a = Clamp(a, 0, 1);
        int i = y * W + x;
        double da = A[i], oa = a + da * (1 - a);
        if (oa <= 0) return;
        R[i] = (c[0] * a + R[i] * da * (1 - a)) / oa;
        G[i] = (c[1] * a + G[i] * da * (1 - a)) / oa;
        B[i] = (c[2] * a + B[i] * da * (1 - a)) / oa;
        A[i] = oa;
    }

    // Supersampled shape fill inside a rectangle (ox,oy,w,h); predicate in local coords.
    static void Fill(int ox, int oy, int w, int h, Func<double, double, bool> inside, double[] c, double alpha)
    {
        const int N = 4;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int hit = 0;
                for (int sy = 0; sy < N; sy++)
                    for (int sx = 0; sx < N; sx++)
                        if (inside(x + (sx + 0.5) / N, y + (sy + 0.5) / N)) hit++;
                if (hit > 0) Blend(ox + x, oy + y, c, alpha * hit / (double)(N * N));
            }
    }

    static bool InTri(double px, double py, double ax, double ay, double bx, double by, double cx, double cy)
    {
        double d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by);
        double d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy);
        double d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay);
        bool neg = d1 < 0 || d2 < 0 || d3 < 0, pos = d1 > 0 || d2 > 0 || d3 > 0;
        return !(neg && pos);
    }

    static double[] Lerp(double[] a, double[] b, double t)
    {
        t = Clamp(t, 0, 1);
        return new[] { a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t };
    }

    // ---- parts ----
    static void Background()
    {
        for (int y = 0; y < 128; y++)
            for (int x = 0; x < 128; x++)
            {
                double low = 0.65 * VNoise(x / 32.0, y / 32.0, 4, 4, 1) + 0.35 * VNoise(x / 16.0, y / 16.0, 8, 8, 2);
                double grain = 0.6 * VNoise(x / 4.0, y / 4.0, 32, 32, 3) + 0.4 * VNoise(x / 2.0, y / 2.0, 64, 64, 4);
                double fiber = VNoise(x / 16.0, y / 2.0, 8, 64, 5);
                double v = 0.5 * low + 0.25 * grain + 0.25 * fiber;
                double shade = 1 + (v - 0.5) * 0.20;
                double warm = (low - 0.5) * 6; // slight yellowing in blotches
                double r = Paper[0] * shade + warm, g = Paper[1] * shade, b = Paper[2] * shade - warm;
                double sp = Hash(x, y, 9);
                if (sp > 0.9965) { r *= 0.86; g *= 0.83; b *= 0.80; }      // dark speckle
                else if (sp < 0.004) { r *= 1.02; g *= 1.02; b *= 1.03; } // light fleck
                int i = y * W + x;
                R[i] = Clamp(r, 0, 255); G[i] = Clamp(g, 0, 255); B[i] = Clamp(b, 0, 255); A[i] = 1;
            }
    }

    // Distance from point (lx,ly) to an L-shaped line inset by c (in corner-local coords).
    static double LDist(double lx, double ly, double c)
    {
        double h = lx >= c ? Math.Abs(ly - c) : Math.Sqrt((lx - c) * (lx - c) + (ly - c) * (ly - c));
        double v = ly >= c ? Math.Abs(lx - c) : Math.Sqrt((lx - c) * (lx - c) + (ly - c) * (ly - c));
        return Math.Min(h, v);
    }

    static void Frame()
    {
        const int OX = 128;
        for (int y = 0; y < 64; y++)
            for (int fx = 0; fx < 64; fx++)
            {
                if (fx >= 16 && fx < 48 && y >= 16 && y < 48) continue; // cleared center
                double px = fx + 0.5, py = y + 0.5;
                double lx = px < 32 ? px : 64 - px;
                double ly = py < 32 ? py : 64 - py;

                // deckled (torn) outer edge, periodic every 32px so edges tile seamlessly
                int sH = py < 32 ? 11 : 12, sV = px < 32 ? 13 : 14;
                double nH = 0.6 * Edge1D(px, 32, 4, sH) + 0.4 * Edge1D(px, 32, 2, sH + 20);
                double nV = 0.6 * Edge1D(py, 32, 4, sV) + 0.4 * Edge1D(py, 32, 2, sV + 20);
                double e = Math.Min(ly - (0.2 + 1.6 * nH), lx - (0.2 + 1.6 * nV));
                if (lx < 4 && ly < 4) e = Math.Min(e, 4 - Math.Sqrt((4 - lx) * (4 - lx) + (4 - ly) * (4 - ly)) - 0.4);
                double cover = Clamp(e + 0.5, 0, 1);
                if (cover <= 0) continue;

                // aged / burnt rim fading into the paper
                double mott = 0.75 + 0.5 * VNoise(px / 4.0, py / 4.0, 16, 16, 15);
                double rimA = e < 1.4 ? 1.0 : 0.70 * Math.Exp(-(e - 1.4) / 3.4) * mott;
                double[] rimC = Lerp(Burnt, Tan, (e - 0.5) / 7.0);
                // where no paper lies beneath (outer 2px) the rim must be opaque
                if (Math.Min(lx, ly) < 2.5) rimA = Math.Max(rimA, 1.0);
                Blend(OX + fx, y, rimC, rimA * cover);

                // double ink rule
                double d1 = LDist(lx, ly, 6.0);
                Blend(OX + fx, y, Ink, 0.85 * Clamp(0.8 + 0.5 - d1, 0, 1));
                double d2 = LDist(lx, ly, 8.6);
                Blend(OX + fx, y, Ink, 0.50 * Clamp(0.4 + 0.5 - d2, 0, 1));

                // corner ornament: ink diamond with a paper eye
                double dd = Math.Abs(lx - 6.0) + Math.Abs(ly - 6.0);
                Blend(OX + fx, y, Ink, 0.95 * Clamp((3.8 - dd) / 1.414 + 0.5, 0, 1));
                double de = Math.Sqrt((lx - 6.0) * (lx - 6.0) + (ly - 6.0) * (ly - 6.0));
                Blend(OX + fx, y, Paper, 0.9 * Clamp(0.9 + 0.5 - de, 0, 1));
            }
    }

    static void Arrows()
    {
        Fill(152, 16, 16, 8, (x, y) => InTri(x, y, 2, 7.5, 14, 7.5, 8, 1), Ink, 0.9);   // up
        Fill(152, 40, 16, 8, (x, y) => InTri(x, y, 2, 0.5, 14, 0.5, 8, 7), Ink, 0.9);   // down
        Fill(144, 24, 8, 16, (x, y) => InTri(x, y, 7.5, 2, 7.5, 14, 1, 8), Ink, 0.9);   // left
        Fill(168, 24, 8, 16, (x, y) => InTri(x, y, 0.5, 2, 0.5, 14, 7, 8), Ink, 0.9);   // right
    }

    static void Cursor()
    {
        const int OX = 128, OY = 64;
        for (int y = 0; y < 32; y++)
            for (int x = 0; x < 32; x++)
            {
                int ring = Math.Min(Math.Min(x, 31 - x), Math.Min(y, 31 - y));
                bool corner = (x == 0 || x == 31) && (y == 0 || y == 31);
                if (ring == 0) Blend(OX + x, OY + y, Ink, corner ? 0.25 : 0.75);
                else if (ring == 1) Blend(OX + x, OY + y, Burnt, 0.45);
                else Blend(OX + x, OY + y, Tan, 0.30);
            }
    }

    static void Pause()
    {
        int[] dy = { 0, 1, 2, 1 };
        for (int f = 0; f < 4; f++)
        {
            int ox = 160 + (f % 2) * 16, oy = 64 + (f / 2) * 16;
            double cx = 8, cy = 10.5 + dy[f] - 1, r = 3.6;
            double tipY = cy - 7.5;
            Func<double, double, bool> drop = (x, y) =>
                (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r ||
                InTri(x, y, cx, tipY, cx - 3.2, cy - 1.6, cx + 3.2, cy - 1.6);
            Fill(ox, oy, 16, 16, drop, Ink, 0.95);
            double hx = cx - 1.3, hy = cy - 1.0;
            Fill(ox, oy, 16, 16, (x, y) => (x - hx) * (x - hx) + (y - hy) * (y - hy) <= 0.9 * 0.9, Paper, 0.75);
        }
    }

    static void BattleArrows()
    {
        for (int f = 0; f < 2; f++)
        {
            int ox = 128 + f * 32, oy = 96;
            double[] fill = f == 0 ? Wax : WaxHi;
            // upward pointer like the RTP, ink outline + wax-red body + paper glint
            Fill(ox, oy, 32, 32, (x, y) => InTri(x, y, 16, 1, 1.5, 30, 30.5, 30), Ink, 1.0);
            Fill(ox, oy, 32, 32, (x, y) => InTri(x, y, 16, 4.2, 4.6, 28, 27.4, 28), fill, 1.0);
            Fill(ox, oy, 32, 32, (x, y) => InTri(x, y, 15, 9, 10, 20, 13, 20), Paper, f == 0 ? 0.35 : 0.5);
        }
    }

    // ---- PNG writer (RGBA8) ----
    static uint[] crcTable;
    static uint Crc(byte[] buf, int off, int len, uint crc = 0xFFFFFFFF)
    {
        if (crcTable == null)
        {
            crcTable = new uint[256];
            for (uint n = 0; n < 256; n++)
            {
                uint c = n;
                for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1;
                crcTable[n] = c;
            }
        }
        for (int i = 0; i < len; i++) crc = crcTable[(crc ^ buf[off + i]) & 0xFF] ^ (crc >> 8);
        return crc;
    }

    static void Chunk(Stream s, string type, byte[] data)
    {
        byte[] len = BitConverter.GetBytes(data.Length); Array.Reverse(len);
        s.Write(len, 0, 4);
        byte[] td = new byte[4 + data.Length];
        for (int i = 0; i < 4; i++) td[i] = (byte)type[i];
        Buffer.BlockCopy(data, 0, td, 4, data.Length);
        s.Write(td, 0, td.Length);
        byte[] crc = BitConverter.GetBytes(Crc(td, 0, td.Length) ^ 0xFFFFFFFF); Array.Reverse(crc);
        s.Write(crc, 0, 4);
    }

    static void SavePng(string path)
    {
        byte[] raw = new byte[H * (1 + W * 4)];
        int p = 0;
        for (int y = 0; y < H; y++)
        {
            raw[p++] = 0;
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                byte a = (byte)Math.Round(Clamp(A[i], 0, 1) * 255);
                raw[p++] = a == 0 ? (byte)0 : (byte)Math.Round(Clamp(R[i], 0, 255));
                raw[p++] = a == 0 ? (byte)0 : (byte)Math.Round(Clamp(G[i], 0, 255));
                raw[p++] = a == 0 ? (byte)0 : (byte)Math.Round(Clamp(B[i], 0, 255));
                raw[p++] = a;
            }
        }
        byte[] z;
        using (var ms = new MemoryStream())
        {
            using (var zs = new ZLibStream(ms, CompressionLevel.Optimal)) zs.Write(raw, 0, raw.Length);
            z = ms.ToArray();
        }
        byte[] ihdr = new byte[13];
        byte[] w = BitConverter.GetBytes(W); Array.Reverse(w);
        byte[] h = BitConverter.GetBytes(H); Array.Reverse(h);
        Buffer.BlockCopy(w, 0, ihdr, 0, 4); Buffer.BlockCopy(h, 0, ihdr, 4, 4);
        ihdr[8] = 8; ihdr[9] = 6; // 8-bit RGBA
        using (var fs = File.Create(path))
        {
            fs.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }, 0, 8);
            Chunk(fs, "IHDR", ihdr);
            Chunk(fs, "IDAT", z);
            Chunk(fs, "IEND", new byte[0]);
        }
    }

    public static void Generate(string path, int seed)
    {
        S = seed;
        R = new double[W * H]; G = new double[W * H]; B = new double[W * H]; A = new double[W * H];
        Background();
        Frame();
        Arrows();
        Cursor();
        Pause();
        BattleArrows();
        SavePng(path);
    }
}
'@

if (-not ('PaperSkin' -as [type])) { Add-Type -TypeDefinition $code -Language CSharp }
$full = [System.IO.Path]::GetFullPath($Out)
[PaperSkin]::Generate($full, $Seed)
Write-Host "Wrote $full"
