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
BUTTONS = ('صلّيت', 'لسه', 'ساعة', 'نصلّي سوا')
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
now = time.time(); clock((int(now - now % 86400) + 8.1 * 3600) * 1000)  # 09:36 in Makkah
sh(f'appops set {P} SYSTEM_ALERT_WINDOW allow')
app(); time.sleep(6); tap('المرشد فوق'); time.sleep(6); shot('on')
for _ in range(40):
    if int(sh(f'ls /data/data/{P}/no_backup | grep -c act_') or 0) >= 12 and 'floating_undo_cup' in sh(f'ls /data/data/{P}/no_backup'): break
    time.sleep(3)
say('acts', sh(f'ls -la /data/data/{P}/no_backup | grep -c floating_')); time.sleep(20)
S = 4  # everything slowed this much, so the slow emulator catches every frame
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

def chat():
    demo('/')
    with Film('2-chat'):
        a = me(); sh(f'input swipe {a[0]} {a[1]} {a[0]-60} 1750 900'); time.sleep(6); say('low', me())
        sh('input tap 500 2190'); time.sleep(9); shot('typing'); say('typing', me())
        sh('input text salam'); time.sleep(2)
        sh('input keyevent 4'); time.sleep(9); shot('typed'); say('back', me())
def video():
    with Film('3-video'):
        demo('/'); sh(f'input tap {int(W*.92)} {TITLE}'); time.sleep(20); shot('video'); say('whole screen', orb())
    before('dhuhr', 0, 6)
    with Film('3b-peek'):
        time.sleep(20); shot('video-asks'); say('peek', orb()); time.sleep(14); say('gone again', orb())
    with Film('3c-after'):
        home(); time.sleep(22); shot('after-video'); say(words())
def one():
    home()
    with Film('1-now'):
        tapme(); time.sleep(10); shot('now'); say(words())
        p = find('كوباية مية')
        if p:
            sh(f'input tap {p[0]} {p[1]}'); time.sleep(6); shot('drank'); state()
            u = find('رجّعها')
            if u: sh(f'input tap {u[0]} {u[1]}')
            time.sleep(5); shot('undrank'); state()
        press('يومي والباقي'); time.sleep(11); shot('more')
    say(words()); sh('input keyevent 4'); time.sleep(6)
def pray():
    press('لسه'); time.sleep(16)
    with Film('8-pray'): time.sleep(110)
def together():
    if not find('نصلّي سوا'):
        shot('no-together'); say(words()); tapme(); time.sleep(8)
    with Film('9-together'):
        press('نصلّي سوا'); time.sleep(30); shot('together')
    say(words()); sh('input keyevent 4'); home()
def yes():
    before('asr', 0, 60); time.sleep(1); app(); home(); before('asr', 0, 5); time.sleep(22); shot('asr')
    with Film('4-undo'):
        press('صلّيت'); time.sleep(2); shot('yes'); u = find('رجّعها'); state()
        if u: sh(f'input tap {u[0]} {u[1]}'); time.sleep(9); shot('undone'); state()
        press('صلّيت'); time.sleep(4)
    time.sleep(30); state()
def swipe():
    before('maghrib', 0, 60); time.sleep(1); app(); home(); before('maghrib', 0, 5); time.sleep(24); shot('maghrib'); say(orb())
    p = find('لسه')
    with Film('5-swipe'):
        time.sleep(1); y = (p[1] if p else 1000) - 130
        path([(400, y)] + line((400, y), (980, y), 12)); time.sleep(6); shot('swiped'); say(orb())
def hold():
    with Film('6-hold'):
        a = me(); sh(f'input swipe {a[0]} {a[1]} {a[0]} {a[1]} 1100'); time.sleep(9); shot('hold'); say(words())
        press('ساعة'); time.sleep(20); shot('asleep'); say(orb(), sh(f'cat /data/data/{P}/shared_prefs/floating_asks.xml | grep quietUntil'))
    before('maghrib', 1, 5); time.sleep(24); shot('still-asleep'); say(orb())
    with Film('7-wake'):
        a = me(); sh(f'input swipe {a[0]} {a[1]} {a[0]} {a[1]} 1100'); time.sleep(8); shot('wake'); press('معايا'); time.sleep(26); shot('awake'); say(words())
def ask(key, name):
    before(key, 0, 60); time.sleep(1); app(); home(); before(key, 0, 4)
    with Film(name): time.sleep(26); shot(name); say(words())
def onecard():
    home()
    with Film('1-card'):
        tapme(); time.sleep(12); shot('card'); sh('input keyevent 4'); time.sleep(8); shot('closed')
def verse():
    ask('dhuhr', '2-open')
    with Film('3-verse'):
        press('لسه'); time.sleep(6); shot('verse'); say(words())
        p = me(); time.sleep(22); shot('verse-gone')
    pass
def yes2():
    ask('asr', '4-open')
    with Film('5-crumple'):
        press('صلّيت'); time.sleep(36); shot('crumpled')
def hold2():
    with Film('6-hold'):
        a = me(); sh(f'input swipe {a[0]} {a[1]} {a[0]} {a[1]} 1100'); time.sleep(9); shot('hold'); press('ساعة'); time.sleep(24); shot('asleep')
for name, f in (('chat', chat), ('card', onecard), ('verse', verse), ('yes', yes2), ('hold', hold2)): step(name, f)
app(); shot('app'); say(words())
c = adb('logcat', '-d')
say('\n'.join(l for l in c.split('\n') if re.search(r'FATAL|FloatingCoach|AndroidRuntime|WindowLeaked|flutter ', l))[-5000:])
