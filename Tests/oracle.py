#!/usr/bin/env python3
"""Runs the original C animation code and prints a fingerprint of its screen every ten frames.

usage: oracle.py <scrnsave source folder> <work folder> <stars|flywin|mystify|marquee> <seed> <frames> [random position 0|1]
Only the animation functions are taken from the source, unchanged; the small Windows below stands in for the rest.
"""
import pathlib, re, subprocess, sys

src, work, name, seed, frames = sys.argv[1:6]
mode = sys.argv[6] if len(sys.argv) > 6 else "0"
code = (pathlib.Path(src) / name / (name.upper() + ".C")).read_bytes().decode("cp1252").replace("\r", "").expandtabs(8)

WINDOWS = r'''
#include <stdio.h>
#include <stdlib.h>
#include <CommonCrypto/CommonDigest.h>
typedef int L32; typedef unsigned int DWORD; typedef unsigned short WORD, UINT; typedef unsigned char BYTE;
enum { W = 640, H = 480 };
static DWORD px[W * H]; static DWORD seedv; static int modev;
static void block(int x, int y, int dx, int dy, DWORD c) {
  for (int j = y; j < y + dy; j++) for (int i = x; i < x + dx; i++) if (i >= 0 && j >= 0 && i < W && j < H) px[j * W + i] = c; }
static const DWORD sys[20] = {0,0x800000,0x008000,0x808000,0x000080,0x800080,0x008080,0xc0c0c0,0xc0dcc0,0xa6caf0,0xfffbf0,0xa0a0a4,
  0x808080,0xff0000,0x00ff00,0xffff00,0x0000ff,0xff00ff,0x00ffff,0xffffff};
static DWORD logical[64]; static int curx, cury; static DWORD pen;
static void lineto(int x1, int y1) { int x = curx, y = cury, dx = abs(x1 - x), dy = abs(y1 - y), sx = x < x1 ? 1 : -1, sy = y < y1 ? 1 : -1, e = dx - dy;
  DWORD c = logical[pen]; while (x != x1 || y != y1) { block(x, y, 1, 1, c); int k = 2 * e; if (k > -dy) { e -= dy; x += sx; } if (k < dx) { e += dx; y += sy; } }
  curx = x1; cury = y1; }
static void *zalloc(size_t n) { return calloc(1, n); }
/* A 16-bit compiler: int is 16 bits and long is 32. */
#define int short
#define long L32
typedef long LONG; typedef short BOOL; typedef void *HANDLE, *HWND, *HDC, *HFONT, *HLOCAL; typedef long *PLONG; typedef int *PINT;
typedef size_t HBRUSH, HPEN, HPALETTE; typedef struct { int x, y; } POINT; typedef struct { int left, top, right, bottom; } RECT, *LPRECT;
typedef struct { int m; } MSG; typedef struct { int nSize; WORD wFlags; } RASTERIZER_STATUS; typedef struct { int tmMaxCharWidth; } TEXTMETRIC;
typedef struct { BYTE peRed, peGreen, peBlue, peFlags; } PALETTEENTRY, *LPPALETTEENTRY;
typedef struct { WORD palVersion, palNumEntries; PALETTEENTRY palPalEntry[1]; } LOGPALETTE, *LPLOGPALETTE;
typedef char *LPSTR, *PSTR;
#undef NULL
#define NULL 0
#define FAR
#define NEAR
#define PASCAL
#define far
#define TRUE 1
#define FALSE 0
#define max(a,b) ((a)>(b)?(a):(b))
#define rand w_rand
#define srand w_srand
#define WM_CREATE 1
#define WM_TIMER 2
#define WM_ERASEBKGND 3
#define WM_DESTROY 4
#define PM_REMOVE 1
#define SM_CXSCREEN 0
#define SM_CYSCREEN 1
#define LPTR 0
#define TT_ENABLED 1
#define LF_FACESIZE 32
#define SYMBOL_CHARSET 2
#define CLIP_TT_ALWAYS 0
#define TRANSPARENT 1
#define TA_CENTER 0
#define TA_BASELINE 0
#define PS_SOLID 0
#define PC_RESERVED 1
#define ETO_OPAQUE 2
#define GRAY_BRUSH 0
#define PATCOPY 2
#define BLACKNESS 0
#define WHITENESS 1
#define FW_NORMAL 400
#define FW_BOLD 700
#define ANSI_CHARSET 0
#define OUT_DEFAULT_PRECIS 0
#define CLIP_DEFAULT_PRECIS 0
#define DEFAULT_QUALITY 0
#define DEFAULT_PITCH 0
#define FF_DONTCARE 0
#define RGB(r,g,b) ((DWORD)(r)|((DWORD)(g)<<8)|((DWORD)(b)<<16))
#define SWAP(c) (((c)&255)<<16|((c)&0xff00)|((c)>>16&255))
#define GetRValue(c) ((BYTE)(c))
#define GetGValue(c) ((BYTE)((c)>>8))
#define GetBValue(c) ((BYTE)((c)>>16))
#define LOWORD(c) ((WORD)(c))
#define HIWORD(c) ((WORD)((DWORD)(c)>>16))
#define PALETTEINDEX(i) (i)
#define GetCurrentTime() seedv
#define GetSystemMetrics(i) ((i) ? H : W)
#define SetTimer(a,b,c,d) 1
#define KillTimer(a,b)
#define GetDC(h) ((HDC)1)
#define ReleaseDC(a,b)
#define PeekMessage(a,b,c,d,e) 0
#define GetClientRect(a,b)
#define GetStockObject(i) 0
#define SelectObject(a,b) (0)
#define DeleteObject(a)
#define DeleteDC(a)
#define LocalAlloc(a,n) zalloc(n)
#define LocalFree(a) free(a)
#define lstrcmpi(a,b) 1
#define lstrlen(s) 11
#define strcat(a,b)
#define DefScreenSaverProc(a,b,c,d) 0
#define SetBkColor(a,c)
#define SetBkMode(a,b)
#define SetTextAlign(a,b)
#define SetTextColor(a,c)
#define CreateIC(a,b,c,d) 0
#define CreateFont(...) 0
#define GetTextFace(a,b,c)
#define GetRasterizerCaps(p,n) ((p)->wFlags = 0)
#define DrawString(a,b,c,d,e)
#define CreatePalette(p) 0
#define SelectPalette(a,b,c) 0
#define RealizePalette(a)
#define CreatePen(a,b,c) (c)
#define AnimatePalette(h,i,n,e) (logical[i] = (e)->peRed << 16 | (e)->peGreen << 8 | (e)->peBlue)
#define MoveTo(d,x,y) (curx = (x), cury = (y))
#define LineTo(d,x,y) lineto(x, y)
#define GetPrivateProfileString(a,b,c,d,e,f)
#define GetPrivateProfileInt(a,b,c,d) (c)
#define GetProfileRgb(a,b,c) (c)
#define GetHeightFromPointSize(n) 0
#define GetTextExtent(a,b,c) (88 | 16 << 16)
#define GetTextMetrics(a,b)
#define ExtTextOut(d,x,y,f,r,s,n,p) (block((r)->left,(r)->top,(r)->right-(r)->left,(r)->bottom-(r)->top,SWAP(dwBColor)), block((int)(x),(int)(y),88,16,SWAP(dwTColor)))
'''
BLT = {"stars": "#define PatBlt(d,x,y,w,h,r) block(x,y,w,h,(r)==WHITENESS?0xffffff:0)\n#define FillRect(a,b,c)\n",
       "flywin": "#define PatBlt(d,x,y,w,h,r) block(x,y,w,h,0)\n#define CreateSolidBrush(i) sys[i]\n"
                 "#define FillRect(d,r,b) block(((RECT*)(r))->left,((RECT*)(r))->top,((RECT*)(r))->right-((RECT*)(r))->left,((RECT*)(r))->bottom-((RECT*)(r))->top,b)\n",
       "mystify": "#define FillRect(a,b,c)\n",
       "marquee": "#define CreateSolidBrush(c) (c)\n#define PatBlt(d,x,y,w,h,r) block(x,y,w,h,SWAP(dwBColor))\n#define FillRect(a,b,c)\n"}

def function(n):
    """One whole function, from the line that names it to the brace that closes it."""
    lines = code.split("\n")
    for i, l in enumerate(lines):
        if re.match(r"[A-Za-z].*\b%s *\(" % n, l) and ";" not in l:
            start = next(k for k in range(i, len(lines)) if lines[k].strip() == "{")
            close = lines[start].replace("{", "}").rstrip()
            return "\n".join(lines[i:next(k for k in range(start, len(lines)) if lines[k].rstrip() == close) + 1])
    sys.exit("no %s in %s" % (n, name))

defines = "\n".join(l for l in code.split("\n") if re.match(r"#define +(SCOPE|\w*WARP\w*|CLICKRANGE|\w+STARS|SIZE|DEF_\w+|Z?RAND|MINTIMERSPEED|"
                    r"NUMBER_POLYGONS|MAX\w+|NUMLINES|BUFFER_LEN|DIV_SPEED|DEFAULT_\w+_COLOR)\b", l))
common = {"stars": """DWORD dwRand; long nX[MAXSTARS], nY[MAXSTARS], nZ[MAXSTARS]; WORD wXScreen,wYScreen,wX2Screen,wY2Screen,wWarpSpeed,wDensity;
void w_srand(DWORD); WORD w_rand(void); void CreateStar(WORD); void GetIniEntries(void){wWarpSpeed=5;wDensity=25;}""",
 "flywin": """DWORD dwRand; long *nX,*nY,*nZ; int *Color,*XOld,*YOld,*SizeOld; WORD wXScreen,wYScreen,wX2Screen,wY2Screen,wWarpSpeed,wDensity;
BOOL bT2Enabled=FALSE; int nPassCount=0; WORD wWarp,wTimerSet=MINTIMERSPEED,wCurrentWarp; HFONT *ahFonts;
#define MAXFONTS 128
void w_srand(DWORD); WORD w_rand(void); void CreateStar(WORD); void GetIniEntries(void){wWarpSpeed=5;wDensity=25;}""",
 "mystify": re.search(r"^DWORD dwRand = 1L;.*?^BOOL fPasswordProtected;", code, re.S | re.M).group(0).replace("BUFFER2_SIZE", "20").replace("BUFFER_SIZE", "20")
   + """
void w_srand(DWORD); WORD w_rand(void); DWORD AdjustColor(DWORD,DWORD,int,int); DWORD GenerateColor(void); WORD GenerateVelocity(void); void DrawPolygon(HDC,HPEN,WORD,WORD);
#undef SelectObject
#define SelectObject(a,b) (pen = (DWORD)(size_t)(b), (HANDLE)0)
void GetFields(void){WORD i;fClearScreen=1;for(i=0;i<NUMBER_POLYGONS;i++){fOn[i]=1;fWalk[i]=1;wLines[i]=5;}}""" if name == "mystify" else "",
 "marquee": """DWORD dwRand,dwTColor,dwBColor; BOOL fMode; char fUnderline='0',fStrikeOut='0',fItalic='0',fBold='0'; BYTE bCharSet; HFONT hfontMessage;
char szBuffer[256],szDefaultText[256]; void w_srand(DWORD); WORD w_rand(void); void LoadStrings(void){} void GetAttributes(void){fMode=modev;}"""}[name]
wanted = {"stars": ["ScreenSaverProc", "srand", "rand", "CreateStar"],
          "flywin": ["TimerProc", "ScreenSaverProc", "srand", "rand", "CreateStar"],
          "mystify": ["ScreenSaverProc", "srand", "rand", "DrawPolygon", "AdjustColor", "GenerateColor", "GenerateVelocity"],
          "marquee": ["ScreenSaverProc", "srand", "rand"]}[name]
main = r'''
#undef int
#undef long
int main(int c, char **v) { seedv = strtoul(v[1], 0, 10); modev = atoi(v[3]); ScreenSaverProc(0, WM_CREATE, 0, 0);
  for (int i = 1; i <= atoi(v[2]); i++) { ScreenSaverProc(0, WM_TIMER, 0, 0); if (i % 10 == 0) { unsigned char d[32]; CC_SHA256(px, sizeof px, d);
    for (int k = 0; k < 8; k++) printf("%02x", d[k]); puts(""); } } }
'''
work = pathlib.Path(work); work.mkdir(parents=True, exist_ok=True)
(work / (name + ".c")).write_text("\n".join([WINDOWS, BLT[name], defines, common] + [function(f) for f in wanted] + [main]))
subprocess.run(["xcrun", "clang", "-std=gnu89", "-w", "-O1", "-fwrapv", "-o", work / name, work / (name + ".c")], check=True)
subprocess.run([work / name, seed, frames, mode], check=True)
