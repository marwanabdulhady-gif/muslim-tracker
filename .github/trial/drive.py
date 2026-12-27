import re, subprocess, time, os
P = 'com.marwanabdulhady.korrasti'
os.makedirs('out', exist_ok=True)
log = open('out/log.txt', 'w')
def say(*a):
    print(*a, flush=True); print(*a, file=log, flush=True)
def sh(c, t=60):
    try: return subprocess.run(['adb', 'shell', c], capture_output=True, text=True, timeout=t).stdout.strip()
    except subprocess.TimeoutExpired: return 'TIMEOUT'
n = 0
def shot(name):
    global n; n += 1
    with open(f'out/{n:02d}-{name}.png', 'wb') as f: subprocess.run(['adb', 'exec-out', 'screencap', '-p'], stdout=f, timeout=60)
def nodes():
    sh('rm -f /sdcard/u.xml; uiautomator dump --windows /sdcard/u.xml'); x = sh('cat /sdcard/u.xml')
    return [(m[1] or m[2], tuple(map(int, m[3:]))) for m in ([None]+list(g) for g in re.findall(r'<node[^>]*? text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x))]
BUTTONS = ('صلّيتها', 'صلّيت', 'لسه', 'ساعة', 'نصلّي سوا')
def tap(text, tries=4):
    for _ in range(tries):
        for t, (a, b, c, d) in nodes():
            if (t == text if text in BUTTONS else text in t):
                sh(f'input tap {(a+c)//2} {(b+d)//2}'); say('tapped', text); return True
        time.sleep(2)
    say('NOT FOUND', text, [t for t, _ in nodes() if t]); return False
def orb():
    w = sh('dumpsys window windows')
    out = []
    for part in w.split('Window #')[1:]:
        if P in part.split('\n')[0] and 'MainActivity' not in part.split('\n')[0]:
            f = re.search(r'\bm?[Ff]rame=\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]', part)
            if f and 'APPLICATION_OVERLAY' in part: out.append(tuple(map(int, f.groups())))
    return out
def phone(): sh('am start -a android.intent.action.DIAL'); time.sleep(4)
def service(): return 'FloatingCoachService' in sh(f'dumpsys activity services {P}')
def tap_orb():
    o = [f for f in orb() if f[2]-f[0] < 400]
    if not o: say('NO ORB', orb(), [l for l in sh('dumpsys window windows').split('\n') if P in l or 'rame' in l][:12]); return
    a, b, c, d = o[0]; sh(f'input tap {(a+c)//2} {(b+d)//2}'); time.sleep(2)
def home(): sh('input keyevent 3'); time.sleep(3)
def app(): sh(f'am start -n {P}/.MainActivity'); time.sleep(4)

import html, json
def adb(*a): return subprocess.run(['adb', *a], capture_output=True, text=True, timeout=90).stdout
def prefs():
    x = sh(f'cat /data/data/{P}/shared_prefs/floating_asks.xml')
    return {k: html.unescape(v) for k, v in re.findall(r'<string name="([^"]+)">(.*?)</string>', x, re.S)}
def state():
    p = prefs(); say('state', {k: p.get(k) for k in ('answers', 'rounds', 'closed', 'shown', 'counted')}, 'missed', re.findall(r'name="(?:missed|turn)" value="\d+"', sh(f'cat /data/data/{P}/shared_prefs/floating_asks.xml')))
def clock(ms):
    sh(f'date @{int(ms/1000)}'); say('clock', sh('date'))
def windows(): return [f for f in orb()]
def words(): return [t for t, (a, b, c, d) in nodes() if re.search('[\u0621-\u064a]', t)][:12]

W, H = 1080, 2400
class Film:
    def __init__(self, name): self.name = name
    def __enter__(self):
        sh('rm -f /sdcard/f.mp4')
        self.p = subprocess.Popen(['adb', 'shell', 'screenrecord --size 720x1600 --bit-rate 9000000 /sdcard/f.mp4']); time.sleep(1.5)
    def __exit__(self, *a):
        sh('pkill -INT screenrecord'); self.p.wait(30); time.sleep(1)
        subprocess.run(['adb', 'pull', '/sdcard/f.mp4', f'out/{self.name}.mp4'], capture_output=True)
def center(f): return (max(f[0], 0) + min(f[2], W)) // 2, (f[1] + f[3]) // 2
def me():
    o = [f for f in orb() if f[2]-f[0] < 400]; say('orb', o); return center(o[0]) if o else (W - 40, 900)
def path(points, up=True):
    c = f'input motionevent DOWN {points[0][0]} {points[0][1]};' + ''.join(f'input motionevent MOVE {x} {y};' for x, y in points[1:])
    if up: c += f'input motionevent UP {points[-1][0]} {points[-1][1]}'
    sh(c, 120)
def line(a, b, n): return [(int(a[0] + (b[0]-a[0])*i/n), int(a[1] + (b[1]-a[1])*i/n)) for i in range(1, n+1)]
def find(text):
    for t, f in nodes():
        if (t == text if text in BUTTONS else text in t): return center(f)
    say('NOT FOUND', text, [t for t, _ in nodes() if t])
say(sh('getprop ro.build.version.sdk'), sh('wm size')); adb('root'); time.sleep(5); adb('wait-for-device')
sh('settings put global auto_time 0; settings put system screen_off_timeout 1800000; settings put system show_touches 1')
sh('cmd alarm set-timezone Asia/Riyadh; setprop persist.sys.timezone Asia/Riyadh; settings put secure immersive_mode_confirmations confirmed')
HER = os.environ.get('HER') == 'true'
now = time.time(); T0 = int(now - now % 86400) + 6.6 * 3600; clock(T0 * 1000)  # 09:36 in Riyadh
sh(f'appops set {P} SYSTEM_ALERT_WINDOW allow')
app(); time.sleep(20); tap('أفتح يومي'); time.sleep(4); shot('app')
for _ in range(100):
    if int(sh(f'ls /data/data/{P}/no_backup | grep -c act_') or 0) >= 20 and 'ask_isha' in sh(f'ls /data/data/{P}/no_backup'): break
    time.sleep(3)
say('acts', sh(f'ls /data/data/{P}/no_backup | grep -c floating_')); time.sleep(15)
PLAN = {a['id'].split()[1]: a for a in json.loads(prefs()['asks']) if a['id'].startswith(sh('date +%F'))}; say(list(PLAN))
S = 2  # everything slowed this much, so the slow emulator catches every frame
home()
sh(f'settings put global animator_duration_scale {S}; settings put global window_animation_scale 0; settings put global transition_animation_scale 0')

sh('settings put secure show_ime_with_hard_keyboard 1')

D='com.example.demo/.MainActivity'
def demo(route): sh('am force-stop com.example.demo'); sh(f'am start -n {D} --es route {route}'); time.sleep(5)
def press(text):
    p = find(text)
    if p: sh(f'input tap {p[0]} {p[1]}')
    return p
H = int(re.findall(r'x(\d+)', sh('wm size'))[-1]); TITLE = {'29': 130, '30': 130}.get(sh('getprop ro.build.version.sdk'), 190)
def tapme():
    x, y = me(); sh(f'input tap {x} {y}')
def step(name, f):
    try: f()
    except Exception as e: say('STEP FAILED', name, repr(e))
def day(): return {a['id'].split()[1]: a for a in json.loads(prefs()['asks']) if a['id'].startswith(sh('date +%F'))}
def before(key, i, sec): clock(day()[key]['times'][i] - sec*1000)
def nudge(): sh('input keyevent 223'); time.sleep(1); sh('input keyevent 224; wm dismiss-keyguard'); time.sleep(2)


def at(h, m=0): clock((int(now - now % 86400) + (h + m / 60 - 3) * 3600) * 1000)
def when(key, what, sec): clock(PLAN[key][what] + sec * 1000)
def twice():
    x, y = me(); sh(f'input tap {x} {y} & sleep 0.12; input tap {x} {y}; wait')
def long():
    a = me(); sh(f'input swipe {a[0]} {a[1]} {a[0]} {a[1]} 1100')
def card(name, wait=11):
    tapme(); time.sleep(wait); shot(name); say(name, words())
def back(): sh('input keyevent 4'); time.sleep(6)
def redo(): app(); time.sleep(3); demo('/')


def off():
    sh('input swipe 300 1100 1050 1100 200'); time.sleep(5)
def adhan():
    demo('/'); when('dhuhr', 'from', -4)
    with Film('06-adhan'): time.sleep(16); shot('adhan')
    with Film('07-soon'):
        press('5 دقايق'); time.sleep(4); shot('soon'); time.sleep(18)
    clock(PLAN['dhuhr']['from'] + 6 * 60000); time.sleep(12); shot('soon-again'); say(words())
    off()
def opens():
    when('dhuhr', 'from', 40 * 60); time.sleep(12); off(); tapme(); time.sleep(7); shot('card-window'); press('افتح كُرّاستي'); time.sleep(14); shot('opened-prayer'); say(words()); demo('/'); time.sleep(6)
def urgent():
    when('dhuhr', 'until', -20 * 60 - 3)
    with Film('08-urgent'): time.sleep(14); shot('urgent'); time.sleep(8)
    say(words()); off(); time.sleep(12); shot('urgent-stays')
    with Film('09-twice'): twice(); time.sleep(5); shot('twice'); press('نسبّح'); time.sleep(5); shot('tasbih')
    x, y = me()
    with Film('10-tasbih'):
        for _ in range(35): sh(f'input tap {x} {y}'); time.sleep(0.15)
        shot('tasbih-35')
    say(words())
    for _ in range(68): sh(f'input tap {x} {y}')
    time.sleep(1.5); shot('tasbih-end'); say(words()); time.sleep(12)
def fill():
    demo('/')
    when('dhuhr', 'from', -4); time.sleep(14); say('pressed', press('صلّيت')); time.sleep(20); shot('logged-dhuhr')
    tapme(); time.sleep(6); shot('card-after-dhuhr'); say(words()); back()
def late():
    # Asr left unticked: the late ask comes before its time runs out
    say(list(day())); when('late_asr', 'from', 6)
    with Film('11-late'): time.sleep(16); shot('late'); say('pressed', press('صلّيتها')); time.sleep(5); shot('late-yes')
    time.sleep(14); say(words()); state()
def maghrib():
    when('maghrib', 'from', -4); time.sleep(14); shot('maghrib'); say('pressed', press('صلّيت')); time.sleep(20); shot('logged-maghrib'); say(list(day()))
def every():
    when('isha', 'from', -4)
    with Film('12-all'): time.sleep(14); shot('isha'); press('صلّيت'); time.sleep(4); shot('all'); time.sleep(7)
    time.sleep(12); say(list(day())); shot('star')
def night():
    when('isha', 'from', 125 * 60); time.sleep(14); shot('quran'); off()
    for _ in range(3): twice(); time.sleep(15)
    sh('input keyevent 4'); clock(PLAN['isha']['from'] + 140 * 60000); time.sleep(32); shot('night-orb')
    with Film('13-night'): tapme(); time.sleep(8); shot('night')
    say(words()); back()
def bed():
    with Film('14-bed'):
        a = me(); to = (int(W * .5 - 61 * W / 411), H - int(110 * W / 411))
        path([a] + line(a, (W // 2, 1300), 6) + line((W // 2, 1300), to, 8), up=False); time.sleep(1); shot('over-bed'); sh(f'input motionevent UP {to[0]} {to[1]}'); time.sleep(3); shot('in-bed'); time.sleep(9); shot('asleep')
def menu():
    at(9, 40); demo('/')
    with Film('04-menu'):
        long(); time.sleep(5); shot('menu'); press('تسبيح'); time.sleep(5); shot('menu-tasbih')
    off(); long(); time.sleep(5); press('سيبني'); time.sleep(5); shot('leave'); off()
for name, f in (('fill', fill), ('late', late), ('maghrib', maghrib), ('all', every), ('night', night)): step(name, f)
c = adb('logcat', '-d')
say('\n'.join(l for l in c.split('\n') if re.search(r'FATAL|FloatingCoach|E AndroidRuntime|WindowLeaked|flutter ', l))[-6000:])
