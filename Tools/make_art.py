"""Draw every picture in the app (ring art, magic circles, twelve endings, icons) as SVG and
export it to Assets.xcassets/Art. The flat four-colour style lives here, not in Swift.

Run: python3 Tools/make_art.py [name-prefix...]   (needs node + playwright + pillow)
Fonts come from Tools/make_fonts.py; run that first.
"""
import io, json, math, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Mezame/Resources/Assets.xcassets/Art"
BUILD = ROOT / "build/art"
BK, BO = "#0b0a10", "#f4f1fa"
VIOLET, VIOLET_D = "#6a1be0", "#4b0fae"
STORY = {"dark": ("#d3122a", "#7e0718"), "isekai": ("#00a896", "#006f64"), "hero": ("#ffc21a", "#e58a00")}


# ---- geometry helpers
def pt(r, a): return f"{r*math.cos(a):.1f} {r*math.sin(a):.1f}"
def star(n, k, r, off=-math.pi/2): return "M" + "L".join(pt(r, off+2*math.pi*((i*k) % n)/n) for i in range(n)) + "Z"
def g(body, x=0, y=0, rot=0, s=1, sy=None, **a):
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return f'<g transform="translate({x} {y}) rotate({rot}) scale({s} {sy or s})" {attrs}>{body}</g>'
def path(d, fill="none", **a): return f'<path d="{d}" fill="{fill}" ' + " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items()) + "/>"
def rays(x, y, n, r, c, w=.07, off=0):
    return f'<g fill="{c}">' + "".join(
        "<path d='M%d %dL%d %dL%d %dZ'/>" % (x, y, x+r*math.cos(a), y+r*math.sin(a), x+r*math.cos(a+w), y+r*math.sin(a+w))
        for a in [off+2*math.pi*i/n for i in range(n)]) + "</g>"
def full(c, h=520): return f'<rect width="390" height="{h}" fill="{c}"/>'


# ---- magic circle: a chant runs around the rim, every story has its own star
CHANT = {"dark": ("深淵より目覚めよ漆黒の眠りを裂きて刻は満ちたり汝の名を呼ぶ声を聞け", 7),
         "isekai": ("止まりし鼓動よ再び鳴れ女神の声に導かれ魂は次なる目覚めへと渡りゆけ", 8),
         "hero": ("千年の封印よ今こそ砕けよ祈りの声は天に届き英雄は夜明けと共に目覚む", 6)}
def circle(story, bg, c=BK, sw=3):
    text, n = CHANT[story]
    ticks = "".join(f'<path d="M{pt(196,i*math.pi/36)}L{pt(206 if i%3 else 214,i*math.pi/36)}"/>' for i in range(72))
    orb = "".join('<circle cx="%s" cy="%s" r="15" fill="%s"/>' % (*pt(172, -math.pi/2+2*math.pi*i/n).split(), bg) for i in range(n))
    if n == 6: s = path(star(3, 1, 172)) + path(star(3, 1, 172, math.pi/2)) + path(star(6, 1, 172), stroke_width=1.5)
    elif n == 8: s = path(star(8, 3, 172)) + path(star(4, 1, 172), stroke_width=1.5) + path(star(4, 1, 172, -math.pi/4), stroke_width=1.5)
    else: s = path(star(n, 3, 172)) + path(star(n, 2, 172), stroke_width=1.5)
    return (f'<g fill="none" stroke="{c}" stroke-width="{sw}"><circle r="250"/><circle r="242" stroke-width="1.5"/><circle r="214"/><circle r="196"/>'
            f'{ticks}{s}<circle r="172"/>{orb}<circle r="76"/><circle r="66" stroke-width="1.5"/></g>'
            f'<path id="rim" d="M-222 0A222 222 0 1 1 222 0A222 222 0 1 1 -222 0" fill="none"/>'
            f'<text fill="{c}" font-size="17" font-family="Min" textLength="1370"><textPath href="#rim">{text*2}</textPath></text>')


# ---- things
FLAME = "M0 0Q-26 -30 -10 -66Q-4 -40 8 -44Q-6 -86 22 -122Q20 -84 38 -76Q42 -98 36 -112Q66 -84 58 -44Q70 -50 72 -64Q88 -28 62 0Z"
WING = "M0 0L-40 -70L-120 -110L-104 -72L-150 -64L-118 -36L-156 -8L-112 -4L-128 34L-80 20L-74 56L-40 30L-20 60Z"
def flame(x, y, s, c): return f'<path d="{FLAME}" transform="translate({x} {y}) scale({s})" fill="{c}"/>'
def wings(y, gap, s, c=BK): return g(path(WING, c), 195-gap, y, 0, s) + g(path(WING, c), 195+gap, y, 0, -s, s)
def feathers(fill, st, flip=1, s=1):
    f = "".join(f'<path d="M0 0C{l*.35:.0f} -{w*.9:.0f} {l*.97:.0f} -{w*.95:.0f} {l} 0C{l*.97:.0f} {w*.7:.0f} {l*.35:.0f} {w*.6:.0f} 0 0Z" transform="rotate({a})"/>'
                for a, l, w in ((30, 84, 18), (12, 112, 20), (-6, 140, 22), (-24, 164, 23), (-42, 176, 23), (-60, 168, 21), (-76, 140, 18)))
    return f'<g transform="scale({s*flip} {s})" fill="{fill}" stroke="{st}" stroke-width="4" stroke-linejoin="round">{f}</g>'
def blade(fill, st, guard, x, y, s, rot=0):
    return (f'<g transform="translate({x} {y}) rotate({rot}) scale({s})" stroke="{st}" stroke-width="5" stroke-linejoin="round">'
            f'<path d="M-22 0L-22 210L0 250L22 210L22 0Z" fill="{fill}"/><path d="M0 6V236" fill="none" stroke-width="3"/>'
            f'<path d="M-74 -22L-60 0L60 0L74 -22L52 -16L-52 -16Z" fill="{guard}"/><path d="M-9 -84L9 -84L9 -16L-9 -16Z" fill="{st}"/><circle cy="-94" r="14" fill="{guard}"/></g>')
def link(x, y, r): return f'<rect x="-21" y="-11" width="42" height="22" rx="11" transform="translate({x} {y}) rotate({r})"/>'
def chains(y, st=BK, sw=8):
    left = "".join(link(28+i*34, y+i*9, 15) for i in range(4))
    right = "".join(link(360-i*34, y-32+i*11, -18) for i in range(4))
    return f'<g fill="none" stroke="{st}" stroke-width="{sw}">{left}{right}</g>'
def hand(x, y, s, r=0, c=BK):
    return f'<path fill="{c}" transform="translate({x} {y}) rotate({r}) scale({s})" d="M-12 160L-12 34L-26 14L-20 6L-10 16L-14 -20L-7 -22L-3 4L-2 -30L5 -30L6 4L12 -24L19 -22L15 10L22 -8L28 -5L18 32L12 44L12 160Z"/>'
def spark(x, y, s, c): return f'<path d="M0 -50Q6 -6 50 0Q6 6 0 50Q-6 6 -50 0Q-6 -6 0 -50Z" transform="translate({x} {y}) scale({s})" fill="{c}" stroke="{BK}" stroke-width="{5/s:.0f}" stroke-linejoin="round"/>'
def tear(x, y, s, r=0): return f'<path d="M0 -40C10 -14 26 0 26 18A26 26 0 0 1 -26 18C-26 0 -10 -14 0 -40Z" transform="translate({x} {y}) rotate({r}) scale({s})" fill="{BO}" stroke="{BK}" stroke-width="{5/s:.1f}"/>'
def arrow(x, y, r, s=1): return g('<path d="M0 0V-120" stroke-width="7"/><path d="M0 -76L-16 -92V-124L0 -108L16 -124V-92Z" fill="%s" stroke-width="5"/>' % BO, x, y, r, s, stroke=BK, fill="none", stroke_linejoin="round")
def wheat(x, y, rot):
    e = "".join(f'<ellipse cx="{sx*11}" cy="{-96-i*17}" rx="8" ry="13" transform="rotate({sx*28} {sx*11} {-96-i*17})"/>' for i in range(5) for sx in (-1, 1))
    return g(f'<path d="M0 0V-170" fill="none" stroke-width="6"/><path d="M0 -40Q-26 -50 -30 -78Q-6 -70 0 -40Z"/>{e}<ellipse cy="-186" rx="8" ry="14"/>', x, y, rot, .92, fill=BO, stroke=BK, stroke_width=4)
def laurel(x, y, r):
    o = ""
    for sx in (-1, 1):
        for i in range(11):
            a = math.radians(90-sx*(14+i*13.6)); t = math.degrees(a)-sx*90
            for off in (-26, 26): o += f'<path d="M0 0Q18 -11 38 0Q18 11 0 0Z" transform="translate({x+r*math.cos(a):.0f} {y+r*math.sin(a):.0f}) rotate({t+off:.0f})"/>'
    return f'<g fill="{BK}">{o}</g><circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{BK}" stroke-width="3" stroke-dasharray="{r*2*math.pi*.86:.0f} 999" transform="rotate(-65 {x} {y})"/>'
CRACK = "M195 316L120 236L128 190L56 120L40 60M195 316L262 226L250 184L322 118L330 70M195 316L88 330L52 300L-6 318M195 316L306 330L340 306L396 326M195 316L128 420L134 462L96 520M195 316L268 414L260 456L304 520M128 190L96 200M250 184L286 196M88 330L70 372M306 330L330 376"
def web(x, y, s, sx=1):
    a = [math.radians(d) for d in (0, 22, 45, 68, 90)]
    spokes = "".join(f"M0 0L{pt(150, q)}" for q in a)
    arcs = "".join("M" + "Q".join([pt(r, a[0])] + [f"{pt(r*.86, (a[i]+a[i+1])/2)} {pt(r, a[i+1])}" for i in range(4)]) for r in (44, 78, 112, 142))
    return g(f'<path d="{spokes}{arcs}"/>', x, y, 0, s*sx, s, fill="none", stroke=VIOLET, stroke_width=3)

FIST = '<path d="M70 196L62 290L206 292L190 196Z"/><path d="M30 70Q30 40 58 38Q84 36 84 66L84 140L30 140Z"/><path d="M84 58Q84 26 112 26Q138 26 138 58L138 140L84 140Z"/><path d="M138 60Q138 30 164 32Q190 34 190 64L190 138L138 140Z"/><path d="M190 72Q192 48 212 52Q232 56 230 84L226 134L190 138Z"/><path d="M30 128Q18 132 20 154Q22 196 70 204L180 204Q226 198 228 132L190 138L150 140Z"/><path d="M24 140Q40 118 76 126L146 142Q170 150 162 172Q154 188 128 182L62 170"/><path d="M34 98L82 92M88 88L136 86M142 88L188 92M194 98L228 100M36 112L82 106M88 102L136 100M142 102L188 106M194 112L227 114" stroke-width="4" fill="none"/><path d="M66 226L200 222M65 250L202 246M64 272L204 270" stroke-width="4" fill="none"/>'
def friend(c):
    return g(f'''<path d="M-16 236Q-8 206 50 192L114 192Q172 206 180 236L180 300H-16Z" fill="{BK}"/><path d="M52 164L36 214L82 232L128 214L112 164L82 200Z" fill="{BK}" stroke="{BO}" stroke-width="2.5"/>
<path d="M40 122Q38 168 82 194Q126 168 124 122Q124 88 82 86Q40 88 40 122Z" fill="{BO}" stroke="{BK}" stroke-width="5"/><path d="M82 86Q124 88 124 122Q126 168 82 194L88 166L80 150L92 128Z" fill="{c}"/>
<path d="M22 140L8 96L30 104L14 58L46 76L48 34L76 64L98 26L108 68L146 46L134 86L160 80L142 140L128 116L114 134L104 108L86 134L78 104L62 134L54 110L38 140Z" fill="{BK}"/><path d="M48 34L58 74M98 26L94 66M146 46L122 80" stroke="{c}" stroke-width="2.5"/>
<path d="M44 132L74 146L74 138L46 124ZM120 132L90 146L90 138L118 124Z" fill="{BK}"/><path d="M48 142L73 150Q66 160 54 156Z" fill="#fff" stroke="{BK}" stroke-width="2.5"/><path d="M116 142L91 150Q98 160 110 156Z" fill="#fff" stroke="{BK}" stroke-width="2.5"/><circle cx="64" cy="151" r="4" fill="{c}"/><circle cx="100" cy="151" r="4" fill="{BK}"/>
<path d="M62 168Q82 158 102 168Q100 188 82 188Q64 188 62 168Z" fill="{BK}"/><path d="M66 168Q82 161 98 168L96 173L68 173Z" fill="#fff"/><path d="M44 164l10 -4M46 170l10 -4" stroke="{BK}" stroke-width="2.2"/>''', 26, 150, 0, 1.6)
def goddess(c):
    return f'''<path d="M130 44Q50 44 48 130Q46 190 22 224Q6 262 20 380L240 380Q254 262 238 224Q214 190 212 130Q210 44 130 44Z" fill="{BO}" stroke="{BK}" stroke-width="5"/>
<path d="M4 380Q26 232 100 222L160 222Q234 232 256 380Z" fill="{BK}"/><path d="M104 196L104 224Q130 256 156 224L156 196Z" fill="{c}" stroke="{BK}" stroke-width="4"/>
<path d="M74 124Q74 76 130 74Q186 76 186 124Q186 176 158 198Q142 210 130 210Q118 210 102 198Q74 176 74 124Z" fill="#fff" stroke="{BK}" stroke-width="4"/>
<path d="M78 156l14 -5M82 164l12 -4M168 151l14 5M166 160l12 4" stroke="{c}" stroke-width="4" stroke-linecap="round"/>
<ellipse cx="104" cy="136" rx="13" ry="17" fill="{BK}"/><ellipse cx="156" cy="136" rx="13" ry="17" fill="{BK}"/><path d="M104 124l3 8l8 3l-8 3l-3 8l-3 -8l-8 -3l8 -3ZM156 124l3 8l8 3l-8 3l-3 8l-3 -8l-8 -3l8 -3Z" fill="{c}"/>
<path d="M90 110Q104 102 116 110M144 110Q156 102 170 110" fill="none" stroke="{BK}" stroke-width="5" stroke-linecap="round"/><path d="M108 162Q130 154 152 162Q152 196 130 196Q108 196 108 162Z" fill="{BK}"/><path d="M118 186Q130 176 142 186Q138 194 130 194Q122 194 118 186Z" fill="{c}"/>
<path d="M130 46Q64 46 64 134Q82 126 92 98Q104 108 134 92Q150 112 168 98Q178 126 196 134Q196 46 130 46Z" fill="{BO}" stroke="{BK}" stroke-width="4" stroke-linejoin="round"/><path d="M92 98Q104 86 112 66M168 98Q160 84 146 70" fill="none" stroke="{BK}" stroke-width="3.5" stroke-linecap="round"/>
<path d="M130 30L142 52L130 74L118 52Z" fill="{c}" stroke="{BK}" stroke-width="4"/><path d="M130 252l5 12l12 5l-12 5l-5 12l-5 -12l-12 -5l12 -5Z" fill="{c}"/>'''
def eye(c1, c2, pu, slit):
    ir = "".join(f'<path d="M{pt(34,i*math.pi/14)}L{pt(66 if i%2 else 58,i*math.pi/14)}"/>' for i in range(28))
    return f'''<path d="M-168 6Q-90 -88 10 -90Q104 -88 170 -22Q112 82 6 86Q-96 88 -168 6Z" fill="{BO}"/><circle r="76" cy="-6" fill="{c1}"/><g transform="translate(0 -6)" stroke="{c2}" stroke-width="5">{ir}</g><circle r="76" cy="-6" fill="none" stroke="{pu}" stroke-width="8"/><path d="M0 -76Q{slit*2} -6 0 64Q-{slit*2} -6 0 -76Z" fill="{pu}"/><path d="M24 -44L42 -52L36 -30Z" fill="{BO}"/><path d="M-190 14Q-100 -112 10 -112Q112 -108 196 -36L170 -22Q104 -88 10 -90Q-90 -88 -168 6Z" fill="{pu}"/><path d="M-60 -98L-78 -132L-38 -106ZM0 -108L-6 -146L26 -110ZM66 -104L78 -140L92 -92ZM124 -82L150 -112L146 -66Z" fill="{pu}"/><path d="M-168 6Q-96 88 6 86Q112 82 170 -22Q112 70 6 74Q-96 74 -168 6Z" fill="{pu}"/>'''

def hat():
    return f'<g stroke="{BK}" stroke-width="6" stroke-linejoin="round" transform="translate(186 160) rotate(-7)"><path d="M-128 12Q0 -26 128 12Q90 44 0 44Q-90 44 -128 12Z" fill="{BO}"/><path d="M-64 8Q-58 -64 0 -66Q58 -64 64 8Q0 26 -64 8Z" fill="{BO}"/><path d="M-66 8Q-64 -6 -62 -16Q0 4 62 -16Q64 -6 66 8Q0 28 -66 8Z" fill="{BK}"/><path d="M-40 -42L-30 -10M-14 -58L-10 -4M14 -58L10 -4M40 -42L30 -10M-96 16L-60 30M96 16L60 30M-30 38L-24 28M30 38L24 28" fill="none" stroke-width="3"/></g>'
def bandaid(c):
    return f'<g transform="translate(296 208) rotate(38)"><rect x="-58" y="-19" width="116" height="38" rx="19" fill="{BO}" stroke="{BK}" stroke-width="5"/><rect x="-20" y="-19" width="40" height="38" fill="{c}" stroke="{BK}" stroke-width="4"/><path d="M-44 -4h1M-36 6h1M-44 8h1M36 -4h1M44 6h1M36 8h1" stroke="{BK}" stroke-width="5" stroke-linecap="round"/></g>'
def crown(): return path("M118 158L104 84L150 124L195 66L240 124L286 84L272 158Z", BK) + path("M195 96L206 114L195 132L184 114Z", VIOLET)
def confetti(c, d):
    import random
    rnd = random.Random(7); o = ""
    for _ in range(46):
        x, y = rnd.uniform(8, 382), rnd.uniform(70, 510)
        o += f'<path d="{rnd.choice(["M-9 -5H9V5H-9Z","M0 -9L9 7H-9Z","M-4 -12H4V12H-4Z"])}" transform="translate({x:.0f} {y:.0f}) rotate({rnd.uniform(0,180):.0f}) scale({rnd.uniform(.8,1.5):.2f})" fill="{rnd.choice([BO, BO, BK, d])}"/>'
    return o
def popper(x, y, r, sx=1): return g(f'<path d="M-30 0L30 0L0 92Z" fill="{BO}"/><path d="M-20 30L22 24M-11 58L13 52" stroke-width="7"/><ellipse rx="31" ry="11" fill="{BK}"/><path d="M-14 -14Q-40 -40 -22 -66T-34 -104M10 -16Q4 -52 26 -66T16 -108" fill="none" stroke="{BO}" stroke-width="7"/>', x, y, r, sx, 1, stroke=BK, stroke_width=5, stroke_linejoin="round", stroke_linecap="round")
def slime():
    return (path("M60 206Q66 128 132 126Q150 92 200 92Q256 92 270 128Q330 132 334 200Q338 236 320 236Q304 236 304 214Q298 200 288 214L288 268Q286 290 272 290Q258 290 258 268L256 206Q246 190 236 208L236 226Q234 242 222 242Q210 242 208 226L206 204Q188 188 172 206L172 300Q170 324 154 324Q138 324 136 300L136 214Q124 196 112 214L112 238Q110 254 98 254Q86 254 86 238L84 218Q72 226 60 206Z", VIOLET, stroke=BK, stroke_width=6, stroke_linejoin="round")
            + f'<ellipse cx="166" cy="150" rx="12" ry="16" fill="{BK}"/><ellipse cx="226" cy="150" rx="12" ry="16" fill="{BK}"/><circle cx="170" cy="144" r="4" fill="{BO}"/><circle cx="230" cy="144" r="4" fill="{BO}"/><path d="M184 164Q196 176 208 164" fill="none" stroke="{BK}" stroke-width="5" stroke-linecap="round"/><path d="M112 162Q122 142 140 140" fill="none" stroke="{BO}" stroke-width="6" stroke-linecap="round"/>')
def puddle(): return path("M-10 520V494Q40 470 92 486Q140 470 196 484Q258 468 304 486Q352 472 400 492V520Z", VIOLET, stroke=BK, stroke_width=6)
def fort(): return path("M-10 520V300H26V268H56V300H86V268H116V300H146V340H244V300H274V268H304V300H334V268H364V300H400V520Z", BK)
def spider(x, y): return g(f'<path d="M0 -{y+10}V0" stroke-width="3"/><circle r="17" fill="{BK}"/><circle cy="-18" r="10" fill="{BK}"/><path d="M-12 -6Q-34 -20 -36 2M-14 2Q-36 -2 -34 20M-12 10Q-28 14 -22 32M12 -6Q34 -20 36 2M14 2Q36 -2 34 20M12 10Q28 14 22 32" stroke-width="5"/><circle cx="-4" cy="-20" r="2.6" fill="{VIOLET}"/><circle cx="4" cy="-20" r="2.6" fill="{VIOLET}"/>', x, y, fill="none", stroke=BK, stroke_linecap="round")

R, RD = STORY["dark"]; T, TD = STORY["isekai"]; Y, YD = STORY["hero"]
pale = lambda story, rot: g(circle(story, BO, "#cbb6ee", 2.5), 195, 300, rot)
MOUNTAIN = "M0 452L70 420L128 452L190 408L262 452L322 424L390 456L390 530L0 530Z"
# id: (kanji, kanji colour, outline colour, what is behind it, what sits on it)
ENDINGS = {
    "dark_3": ("還", BO, BK, full(R) + rays(195, 316, 24, 560, RD, .1, .04) + f'<circle cx="195" cy="318" r="182" fill="{BK}"/>' + g(path(CRACK, stroke=R, stroke_width=9, stroke_linejoin="round"), 20, 33, 0, .895),
               chains(300, BK, 17) + chains(300, BO, 8)),
    "dark_2": ("拳", BO, BK, full(R) + rays(195, 316, 24, 560, RD, .1, .04) + path(CRACK, stroke=BK, stroke_width=6, stroke_linejoin="round"), bandaid(R)),
    "dark_1": ("約", BO, BK, full(R) + "".join(path(f"M{x} {y}V{y+l}", stroke=RD, stroke_width=7, stroke_linecap="round") for x, y, l in [(20,40,90),(52,190,60),(28,330,120),(88,60,50),(120,20,80),(176,30,60),(236,20,90),(300,40,60),(352,90,110),(372,300,90),(338,400,70),(70,420,70),(250,60,30),(320,200,40),(146,470,40),(232,478,40)]),
               tear(106, 446, 1.15) + tear(290, 196, .8) + tear(330, 446, .7) + tear(64, 230, .6)),
    "dark_0": ("魔", BK, BO, full(BO) + pale("dark", 6) + flame(6, 520, 2.2, VIOLET) + flame(236, 520, 2.2, VIOLET) + wings(316, 74, 1.12) + crown(), ""),
    "isekai_3": ("光", BK, BO, full(T) + rays(195, 316, 20, 620, BO, .13, .09) + f'<circle cx="195" cy="316" r="180" fill="{T}"/>',
                 '<g transform="translate(195 128) rotate(-6)" fill="none"><ellipse rx="112" ry="25" stroke="%s" stroke-width="28"/><ellipse rx="112" ry="25" stroke="%s" stroke-width="16"/></g>' % (BK, BO) + spark(62, 250, .62, BO) + spark(338, 214, .82, BO) + spark(320, 420, .5, BO) + spark(70, 430, .42, BO)),
    "isekai_2": ("祝", BK, BO, full(T) + g(circle("isekai", T, BK, 2.5), 195, 300, 6) + confetti(T, TD), popper(50, 418, 24) + popper(340, 418, -24, -1)),
    "isekai_1": ("村", BK, BO, full(T) + g(circle("isekai", T, BK, 2.5), 195, 300, 6) + wheat(34, 520, -8) + wheat(66, 524, 6) + wheat(330, 524, -6) + wheat(360, 520, 8), hat()),
    "isekai_0": ("粘", BK, BO, full(BO) + pale("isekai", 6) + puddle(), g(slime(), 28, 14, 0, .86, .74)),
    "hero_3": ("暁", BK, BO, full(Y) + rays(195, 330, 20, 620, BO, .13, .09) + f'<circle cx="195" cy="318" r="188" fill="{BO}"/>' + laurel(195, 318, 168) + path(MOUNTAIN, BK), ""),
    "hero_2": ("名", BK, BO, full(Y) + rays(195, 316, 22, 620, YD, .1, .06) + path("M195 78L232 118L286 92L292 146L352 146L336 200L386 226L352 270L384 318L330 336L338 392L282 388L262 440L212 410L170 446L146 396L88 414L88 358L30 348L54 300L10 262L58 234L36 180L94 172L92 114L148 130Z", BO),
               hand(22, 440, 1.1, -8) + hand(70, 470, .95, 5) + hand(118, 486, .8, -4) + hand(368, 436, 1.1, 8) + hand(320, 468, .95, -5) + hand(274, 488, .8, 3) + path("M0 514H390V520H0Z", BK)),
    "hero_1": ("砦", BO, BK, full(Y) + rays(195, 330, 22, 620, YD, .1, .06) + fort(), arrow(98, 232, -52, .95) + arrow(300, 214, 40, 1.05) + arrow(318, 338, 62, .85)),
    "hero_0": ("伝", BK, BO, full(BO) + pale("hero", 6) + flame(-20, 520, 1.5, VIOLET) + flame(296, 520, 1.5, VIOLET) + web(0, 0, 1.5) + web(390, 0, 1.5, -1), spider(318, 236)),
}

ICONS = {  # 80x34, tinted in Swift
    "icon_link": '<g fill="none" stroke="#000" stroke-width="6"><rect x="4" y="7" width="34" height="20" rx="10"/><rect x="42" y="7" width="34" height="20" rx="10"/><path d="M30 17H50"/></g>',
    "icon_broken": '<path d="M8 14A10 10 0 0 1 26 8M30 26L36 16M44 10L50 20M54 26A10 10 0 0 0 72 20" fill="none" stroke="#000" stroke-width="5"/>',
    "icon_dark": '<path d="M10 28L6 4L24 16L40 2L56 16L74 4L70 28Z"/>',
    "icon_isekai": '<path fill-rule="evenodd" d="M10 32Q8 4 40 2Q72 4 70 32ZM28 14a4 5 0 1 0 .1 0ZM52 14a4 5 0 1 0 .1 0Z"/>',
    "icon_hero": '<path fill-rule="evenodd" d="M20 33V15Q20 1 40 1Q60 1 60 15V33ZM37 8V13H31V18H37V28H43V18H49V13H43V8Z"/>',
    "icon_eye": '<path fill-rule="evenodd" d="M12 17Q40 -9 68 17Q40 43 12 17ZM40 5Q51 17 40 29Q29 17 40 5Z"/>',
    "icon_eye_closed": '<path d="M12 12Q40 34 68 12M20 20L14 28M33 25L30 33M47 25L50 33M60 20L66 28" fill="none" stroke="#000" stroke-width="5" stroke-linecap="round"/>',
    "icon_lock": '<path fill-rule="evenodd" d="M27 14V11A13 11 0 0 1 53 11V14H57V33H23V14ZM33 14H47V11A7 6 0 0 0 33 11ZM37 20V28H43V20Z"/>',
}


def layers():
    """name -> (width, height, scale, svg body)"""
    out = {}
    for s, (c, d) in STORY.items():
        out[f"circle_{s}"] = (512, 512, 3, g(circle(s, c), 256, 256))
    out["emblem_dark"] = (390, 400, 3.4, wings(230, 92, .95))
    out["emblem_isekai"] = (390, 400, 3.4, g(feathers(BO, BK, -1), 91, 274) + g(feathers(BO, BK), 299, 274))
    out["emblem_hero"] = (390, 400, 3.4, blade(BK, BK, BK, 67, 148, 1.2, -40) + blade(BK, BK, BK, 323, 148, 1.2, 40) + path("M71 154L247 364M319 154L143 364", stroke=Y, stroke_width=4))
    out["ring_dark"] = (390, 480, 3.4, friend(R))
    out["ring_dark_fist"] = (200, 240, 4.2, g(FIST, 14, 8, 0, .72, fill=BO, stroke=BK, stroke_width=8, stroke_linejoin="round", stroke_linecap="round"))
    out["ring_isekai"] = (390, 480, 3.4, g(feathers(BO, BK, -1), 112, 384) + g(feathers(BO, BK), 278, 384) + g(goddess(T), 66, 188, 0, .99))
    out["ring_hero"] = (390, 480, 3.4, blade(BO, BK, BK, 195, 274, .95) + chains(300)
                        + path("M158 330l-10 14M232 312l12 12M150 316l-14 -6M242 296l14 -8", stroke=BK, stroke_width=5, stroke_linecap="round")
                        + path("M58 480L96 408L140 416L166 384L228 388L250 414L298 404L334 480Z", BK)
                        + hand(28, 392, 1, -6) + hand(76, 420, .86, 4) + hand(362, 388, 1, 7) + hand(318, 420, .86, -4))
    out["flames"] = (390, 260, 3, "".join(flame(*f) for f in [(-30, 262, 2.0, VIOLET_D), (196, 262, 2.1, VIOLET_D), (90, 262, 1.9, VIOLET), (-40, 264, 1.3, VIOLET), (280, 264, 1.4, VIOLET), (180, 264, 1.0, VIOLET)]))
    for k, (kanji, col, line, back, front) in ENDINGS.items():
        out[f"end_{k}_back"] = (390, 520, 3.4, back)
        out[f"end_{k}"] = (390, 520, 3.4, f'<text x="195" y="424" text-anchor="middle" font-family="Min" font-size="310" fill="{col}" stroke="{line}" stroke-width="26" stroke-linejoin="round" paint-order="stroke">{kanji}</text>{front}')
    for k, body in ICONS.items():
        out[k] = (80, 34, 3, body)
    out["AppIcon"] = (512, 512, 2, f'<rect width="512" height="512" fill="{VIOLET}"/>' + g(circle("dark", VIOLET, VIOLET_D, 5), 256, 256, 0, 1.16) + g(eye(R, "#ff8a96", BK, 15), 256, 268, -4, 1.18))
    return out


def save(name, png, w, h, scale):
    img = Image.open(io.BytesIO(png))
    if name == "AppIcon":
        img.convert("RGB").save(ART.parent / "AppIcon.appiconset/AppIcon.png", optimize=True); return
    folder = ART / f"{name}.imageset"; folder.mkdir(parents=True, exist_ok=True)
    img = img.convert("RGBA")
    if img.getextrema()[3][0] == 255:  # see-through pictures stay full colour: a palette would shift the flat areas
        img = img.convert("RGB").quantize(96, dither=Image.Dither.NONE)
    img.save(folder / f"{name}.png", optimize=True)
    props = {"properties": {"template-rendering-intent": "template"}} if name.startswith("icon_") else {}
    (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "3x"}],
                                                      "info": {"author": "xcode", "version": 1}} | props, indent=1))


def main():
    want = [(k, v) for k, v in layers().items() if len(sys.argv) < 2 or k.startswith(tuple(sys.argv[1:]))]
    BUILD.mkdir(parents=True, exist_ok=True)
    ART.mkdir(parents=True, exist_ok=True)
    (ART / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=1))
    jobs = [{"name": k, "w": w, "h": h, "scale": s, "body": b} for k, (w, h, s, b) in want]
    (BUILD / "jobs.json").write_text(json.dumps(jobs))
    js = """const {chromium}=require('playwright'),fs=require('fs');(async()=>{const [dir,font]=process.argv.slice(1);
const jobs=JSON.parse(fs.readFileSync(dir+'/jobs.json'));const b=await chromium.launch();
const css="@font-face{font-family:Min;src:url(data:font/ttf;base64,"+fs.readFileSync(font).toString('base64')+")}body{margin:0;background:transparent}svg{display:block}";
const run=async()=>{for(let j;j=jobs.shift();){const p=await b.newPage({viewport:{width:j.w,height:j.h},deviceScaleFactor:j.scale});
await p.setContent(`<style>${css}</style><svg xmlns="http://www.w3.org/2000/svg" width="${j.w}" height="${j.h}" viewBox="0 0 ${j.w} ${j.h}">${j.body}</svg>`);
await p.evaluate(()=>document.fonts.load('20px Min','目').then(()=>document.fonts.ready));
fs.writeFileSync(dir+'/'+j.name+'.png',await p.screenshot({omitBackground:true}));await p.close()}};
await Promise.all([run(),run(),run(),run()]);await b.close()})()"""
    subprocess.run(["node", "-e", js, str(BUILD), str(ROOT / "Mezame/Resources/ShipporiMinchoB1-ExtraBold.ttf")], check=True,
                   env=os.environ | {"NODE_PATH": os.environ.get("NODE_PATH", "/opt/node22/lib/node_modules")})
    with ThreadPoolExecutor() as ex:
        list(ex.map(lambda kv: save(kv[0], (BUILD / f"{kv[0]}.png").read_bytes(), *kv[1][:3]), want))
    print(len(want), "pictures,", sum(p.stat().st_size for p in ART.rglob("*.png")) // 1024, "KB")


if __name__ == "__main__":
    main()
