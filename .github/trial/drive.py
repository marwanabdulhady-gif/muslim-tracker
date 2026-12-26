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
BUTTONS = ('صلّيت', 'لسه')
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
        if text in t: return center(f)
    say('NOT FOUND', text, [t for t, _ in nodes() if t])
say(sh('getprop ro.build.version.sdk'), sh('wm size')); adb('root'); time.sleep(5); adb('wait-for-device')
sh('settings put global auto_time 0; settings put system screen_off_timeout 1800000; settings put system show_touches 1')
now = time.time(); clock((int(now - now % 86400) + 6.6 * 3600) * 1000)  # 09:36 in Makkah
sh(f'appops set {P} SYSTEM_ALERT_WINDOW allow')
app(); time.sleep(6); tap('المرشد فوق'); time.sleep(6); shot('on')
for _ in range(40):
    if int(sh(f'ls /data/data/{P}/no_backup | grep -c act_') or 0) >= 12: break
    time.sleep(3)
say('acts', sh(f'ls -la /data/data/{P}/no_backup | grep -c floating_')); time.sleep(20)
phone(); time.sleep(5); shot('resting')
with Film('1-page'):
    time.sleep(1); x, y = me(); sh(f'input tap {x} {y}'); time.sleep(3)
    w = None
    time.sleep(1)
shot('page'); w = find('كوباية'); hero = None; say(words())
if w:
    with Film('2-water'):
        sh(f'input tap {w[0]} {w[1]}'); time.sleep(3.5); sh(f'input tap {w[0]} {w[1]}'); time.sleep(2.5); shot('water')
        sh('input keyevent 4'); time.sleep(6)
shot('closed')
with Film('3-drag'):
    a = me(); m = (W//2, 1300)
    path([a] + line(a, m, 8) + line(m, (250, 900), 7) + line((250, 900), (700, 700), 7), up=False); shot('held')
    sh('input motionevent UP 700 700'); time.sleep(2.5)
    a = me(); sh(f'input swipe {a[0]} {a[1]} {W//2} {a[1]+500} 160'); time.sleep(6)
shot('tucked')
plan = {a['id'].split()[1]: a for a in json.loads(prefs()['asks']) if a['id'].startswith(sh('date +%F'))}
def before(key, i, sec=12): clock(plan[key]['times'][i] - sec*1000)
before('dhuhr', 0, 40); time.sleep(1); phone()
before('dhuhr', 0, 8)
with Film('4-ask'): time.sleep(17)
shot('ask'); say('windows', orb()); say(words()); l = find('لسه')
if l:
    with Film('5-later'): sh(f'input tap {l[0]} {l[1]}'); time.sleep(9)
shot('later'); state()
time.sleep(6); shot('sign')
before('dhuhr', 1, 8); time.sleep(17); shot('ask-2'); say(words()); l = find('صلّيت')
if l:
    with Film('6-yes'): sh(f'input tap {l[0]} {l[1]}'); time.sleep(9)
state()
with Film('7-away'):
    a = me(); m = (W//2, 1500)
    path([a] + line(a, m, 8), up=False); shot('target'); path_end = (W//2, 2100)
    sh(''.join(f'input motionevent MOVE {x} {y};' for x, y in line(m, path_end, 6)) ); shot('over-target')
    sh(f'input motionevent UP {path_end[0]} {path_end[1]}'); time.sleep(3)
shot('gone'); say('service', service())
app(); shot('app'); say(words())
c = adb('logcat', '-d')
say('\n'.join(l for l in c.split('\n') if re.search(r'FATAL|FloatingCoach|AndroidRuntime|WindowLeaked|flutter ', l))[-5000:])
