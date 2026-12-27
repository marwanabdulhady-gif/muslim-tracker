import os, re, subprocess, time
P = 'com.marwanabdulhady.korrasti'
os.makedirs('out', exist_ok=True)
log = open('out/log.txt', 'w')
def say(*a):
    print(*a, flush=True); print(*a, file=log, flush=True)
def sh(c, t=60):
    try: return subprocess.run(['adb', 'shell', c], capture_output=True, text=True, timeout=t).stdout
    except subprocess.TimeoutExpired: return 'TIMEOUT'
def shot(n):
    open(f'out/{n}.png', 'wb').write(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True).stdout)
def now(): return int(sh('date +%s%3N'))
def playing():
    return [l.strip() for l in sh('dumpsys audio').splitlines() if 'USAGE_ALARM' in l and 'state:started' in l]
def service(): return 'AdhanService' in sh(f'dumpsys activity services {P}')
def notes(): return re.findall(r'android\.title=String \((.*?)\)', '\n'.join(re.findall(rf'NotificationRecord\(.*?pkg={P}[\s\S]*?(?=NotificationRecord\(|\Z)', sh('dumpsys notification --noredact'))))
def alarm(): return [l.strip() for l in sh('dumpsys alarm').splitlines() if 'korrasti.adhan.RING' in l or (P in l and 'Alarm clock' in l)][:3]
def tap(text):
    sh('uiautomator dump /sdcard/u.xml'); x = sh('cat /sdcard/u.xml')
    m = re.search(rf'text="{text}"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)
    if not m: return False
    a = list(map(int, m.groups())); sh(f'input tap {(a[0]+a[2])//2} {(a[1]+a[3])//2}'); return True
def state(n): say(n, '| playing', len(playing()), '| service', service(), '| notes', notes(), '| pid', sh(f'pidof {P}').strip())
def until(ms):
    while (d := ms - now()) > 0: time.sleep(min(d / 1000, 5))
def close():
    sh('input keyevent HOME'); time.sleep(2); sh(f'am kill {P}'); time.sleep(1)
    say('closed, pid:', repr(sh(f'pidof {P}').strip()))

say('api', sh('getprop ro.build.version.sdk').strip())
sh('settings put global hidden_api_policy 1')
sh('logcat -G 8M'); sh('logcat -c'); sh(f'monkey -p {P} -c android.intent.category.LAUNCHER 1')
T = 0
for _ in range(30):
    time.sleep(1)
    m = re.search(r'TRIAL planned (\d+)', sh('logcat -d -s flutter'))
    if m: T = int(m[1]); break
assert T, sh('logcat -d | tail -80')
say(sh('logcat -d -s flutter | grep TRIAL'))
time.sleep(2); shot('0-settings-ask'); say('before permission', alarm())
sh(f'appops set {P} SCHEDULE_EXACT_ALARM allow'); time.sleep(3)
say('after permission', alarm()); say(re.findall(r'Next alarm clock information[\s\S]{0,300}', sh('dumpsys alarm'))[:1])
sh('input keyevent HOME'); time.sleep(1); sh(f'monkey -p {P} -c android.intent.category.LAUNCHER 1'); time.sleep(3); shot('1-settings')
close()
sh('dumpsys battery unplug'); sh('input keyevent SLEEP'); say('doze', sh('dumpsys deviceidle force-idle').strip())

until(T + 90_000 - 3000); state('A just before')
for i in range(8):
    if playing(): break
    time.sleep(1)
say('A started after ms', now() - T - 90_000); state('A asleep phone, sounding?'); say(playing())
sh('input keyevent WAKEUP'); time.sleep(1); shot('2-lock'); sh('wm dismiss-keyguard'); time.sleep(1); shot('3-heads-up')
sh('cmd statusbar expand-notifications'); time.sleep(2); shot('4-shade')
say('tapped stop', tap('وقّف')); time.sleep(1); state('A after stop'); sh('cmd statusbar collapse')
sh('dumpsys deviceidle unforce'); sh('dumpsys battery reset')

until(T + 150_000 + 4000); state('B sounding?'); sh('input keyevent VOLUME_DOWN'); time.sleep(1); state('B after volume button')
until(T + 210_000 + 4000); state('C sounding?'); sh("cmd notification post -t Ping ping 'a message with a sound'"); time.sleep(4); state('C after another app pinged'); until(T + 210_000 + 24_000); state('C after its end'); shot('5-ended')
say('dnd', sh('cmd notification set_dnd priority')); close()
until(T + 270_000 + 4000); state('D do not disturb: a note only'); say(sh('cmd notification set_dnd off'))
say('reinstall', subprocess.run(['adb', 'install', '-r', 'apks/app.apk'], capture_output=True, text=True).stdout.strip()[-60:])
time.sleep(4); say('after update', alarm())
until(T + 360_000 + 4000); state('E after an update, app never opened')
sh('cmd statusbar expand-notifications'); time.sleep(2); say('tapped note', tap('دخل وقت العشاء')); time.sleep(6)
say(sh('logcat -d -s flutter | grep TRIAL')); state('E opened from the note'); shot('6-opened')
for name, at in (('F', 440_000), ('G', 520_000)):
    close(); sh('cmd statusbar collapse'); sh('dumpsys battery unplug'); sh('input keyevent SLEEP'); time.sleep(5); say('doze', sh('dumpsys deviceidle force-idle').strip())
    until(T + at + 5000); state(name + ' closed and asleep, sounding?')
    sh('input keyevent VOLUME_DOWN'); time.sleep(1); state(name + ' after a volume button, still asleep')
    sh('input keyevent WAKEUP'); sh('wm dismiss-keyguard'); sh('dumpsys deviceidle unforce')
say('crashes', sh('logcat -d -b crash')[-1500:]); say(sh("logcat -d | grep -E ' Adhan *:|AudioHardening|AlarmManager.*korrasti|Killing.*korrasti|Start proc.*korrasti|ForegroundService.*korrasti|Background start' | tail -60"))
