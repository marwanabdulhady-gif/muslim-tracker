#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
فاحص حزمة «كراستي» البحثية — أداة فحص آلي قابلة لإعادة التشغيل.

الاستخدام:
    python3 docs/kurasati-research/tools/check_kurasati_package.py [--strict]

الفحوص:
    1) سلامة السجل الآلي JSON وعدّاداته
    2) نزاهة الأحكام (لا مصدر `unverified` · وكل مصدر غير `verified` له سبب مكتوب)
    3) فريدة المعرّفات · سلامة التبويبات · اكتمال الحلقات 1..45
    4) ترميز UTF-8 (صفر CJK / U+FFFD)
    5) شوائب التوليد: كلمة عربية تحوي حروفًا لاتينية · التصاق عربي–لاتيني
    6) اتّصال جدول التصحيحات في `00`
    7) حضور معرّفات الحلقات في `05` وفي الموسوعة الجامعة
    8) بنية جداول Markdown
    9) سلامة المراجع الداخلية بين الملفات
    10) **فحص التقاطس: ISBN لا يُنسب إلى كتابين مختلفين**
    11) **فحص التقاطس: رقم المقطع لا يتكرّر بعنوانين مختلفين**
    12) **مطابقة رقم الصفحات بين السجل الآلي وملفات 01/02/03**
    13) عدم وجود ادعاء مرفوض بلا وسم حذف · ووجود سبب لكل ⚪
    14) **بنية ملف الجرد الشامل** (`11`): أعمدة · حكم · Sprint · حالة · سند · ترقيم متصل
    15) **اتساق أرقام الجرد** مع صفوفه الفعلية
    16) **القائمة السوداء على نصوص التطبيق** (ar + en) — مع استثناء الصيغة المعتمدة
    17) **R14**: كل ذكر لـ«66 يومًا» يحمل صيغة الوسيط كاملة
    18) **R16**: كل نصّ من الحلقة 2 يحمل وسم «من حلقة هندسية»
    19) **قواعد UX الملزمة** غير مخروضة في نصوص التطبيق

خروج الرمز: 0 إذا لم يكن هناك إخفاق · 1 غير ذلك.
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys
import unicodedata
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
PKG = os.path.dirname(HERE)

MD_FILES = [
    '00-الفهرس-والمنهجية.md',
    '01-الكتب-التراثية-الشرعية.md',
    '02-الأعمال-العربية-المعاصرة.md',
    '03-الكتب-والدراسات-الغربية.md',
    '04-تحفة-العروس-قسمًا-قسمًا.md',
    '05-الحلقات-45-حلقة-بحلقة.md',
    '06-الأدوات-والأرقام-والدراسات-الموثقة.md',
    '07-خريطة-الربط-بتطبيق-كراستي.md',
    '08-موجة-البحث-العميق-تقرير-التوثيق.md',
    '09-موجة-البحث-العميق-الثانية-تقرير-التوثيق.md',
    '10-موجة-البحث-العميق-الثالثة-تقرير-التوثيق.md',
    '11-جرد-أفكار-UX-الشامل.md',
    'Kurasati Master 45 Episodes All Sources Compendium.md',
    'Kurasati Master Ux Books Research Spec.md',
]
REGISTRY = 'kurasati-sources-registry.json'

EXPECTED = {'sources': 96, 'episodes': 45, 'banned_strings': 36, 'ux_rules': 20}
LEDGER_LAST = 96

# رموز خطرة داخل النص العربي (حروف لاتينية مدسوسة)
LATIN_IN_ARABIC = re.compile(r'[ء-ي]{2,}(?:[-._][A-Za-z][A-Za-z0-9]*)+|[ء-ي]{2,}[A-Za-z][A-Za-z0-9]*[ء-ي]+')
LATIN_GLUE = re.compile(r'[ء-ي][a-z]{2,}|[a-z]{2,}[ء-ي]')
CJK = re.compile(r'[　-〿一-鿿가-힯！-｠�]')
ISBN_RE = re.compile(r'\b(97[89][0-9][0-9\- ]{8,17}[0-9Xx])\b')
SECTION_RE = re.compile(r'^(#{2,4})\s*(?:§\s*)?(\d+(?:\.\d+)?)\s*[\.\)\-–]\s*(.+?)\s*$')
ANY_NUM_HEAD = re.compile(r'^(#{2,4})\s*(?:§\s*)?(\d+(?:\.\d+)*[.)]?)\s+(.+?)\s*$')

# مصطلحات مركّبة مشروعة داخل النص العربي (تُستثنى من فحص الخلط اللغوي)
LEGIT_MIXED = ('غير-fiction', 'مراجعة-umbrella')

# عناوين «ميتافِرافية» — أقسام تُعيد ذكر بيانات كتب أخرى عمدًا (تصحيح وملخّص)
META_HEADINGS = ('تصحيح', 'ملخص', 'جدول التصحيح', 'تقرير', 'موجة', 'خريطة', 'فهرس',
                 'المراجع', 'المصادر', 'منهجية')

# علامات تدل على أن السطر *ينسب* الرقم إلى كتاب آخر (تصحيح مقصود)
ATTRIBUTION_MARKERS = (
    'يخصّ', 'يخص ', 'لا يُنسب', 'لا ينسب', 'لا يُسند', 'لا يُذكر', 'خارج النطاق',
    'لا يدخل', 'لا يُدرج', 'تصحيح', 'تصحيح جوهري', '❌', '⛔', 'خلط',
)

MARK_DELETE = ('حُذف', 'حُذفت', 'محذوف', 'مُختلَق', 'غير موجود', '❌', '⛔', 'لا يُذكر',
               'مرفوض', 'تصحيح', 'ليس زرّ', 'لا زرّ', 'خارج النطاق', 'يُحذف', 'لا يدخل',
               'لا يُدرج', 'كان', 'مُشوَّه')
MARK_PALE = ('لم يُتحقق', 'لم تُفحص', 'قيد', 'محدِّد', 'يحتاج مصدرًا', 'يُحذف', 'لا يُدرج',
             'لم يُجلب', 'ملخص', 'كان', 'قاعدة الحكم', 'رموز الحكم', 'الأحكام', 'فجوة',
             'فجوات', 'بلا بيانات', 'غير متحقَّق', 'لا يُكتب', 'إغلاق', 'بلا سبب',
             'يُمنع من الظهور', 'غير موجود', 'مستوحى', 'بلا ترقيم', 'رقم', 'تُحذف')


class Report:
    def __init__(self) -> None:
        self.failures: list[str] = []
        self.warnings: list[str] = []
        self.checks = 0

    def ok(self, msg: str) -> None:
        self.checks += 1
        print('  ✅', msg)

    def fail(self, msg: str) -> None:
        self.checks += 1
        self.failures.append(msg)
        print('  ❌', msg)

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)
        print('  ⚠️ ', msg)

    def expect(self, cond: bool, ok_msg: str, fail_msg: str) -> bool:
        if cond:
            self.ok(ok_msg)
        else:
            self.fail(fail_msg)
        return cond


def read(path: str) -> str:
    return io.open(path, encoding='utf-8').read()


def norm(t: str) -> str:
    t = unicodedata.normalize('NFKC', t)
    t = re.sub(r'[«»“”‘’\[\](){}*`|:—–\-.،؛؟!؟/]', ' ', t)
    t = re.sub(r'[ًٌٍَُِّْ]', '', t)
    return ' ' + re.sub(r'\s+', ' ', t).strip() + ' '


def strip_code(line: str) -> str:
    """يزيل الأكواد والروابط وأسماء الملفات قبل الفحص اللغوي."""
    line = re.sub(r'`[^`]*`', '', line)
    line = re.sub(r'\[[^\]]*\]\([^)]*\)', '', line)
    line = re.sub(r'\b\d\d-[^\s|]+\.md\b', '', line)
    return line


def norm_app(t: str) -> str:
    """تطبيع قوي لنصوص التطبيق العربية/الإنجليزية.

    يزيل التشكيل، ويوحّد الأرقام الهندية، ويوحّد الهمزات والتاء المربوطة
    والياء، ويُسقط الألف النهائي — حتى تُطابَق «66 يومًا» على «66 يوم».
    """
    t = unicodedata.normalize('NFKC', t)
    t = re.sub(r'[ً-ْٰـ]', '', t)
    for a, b in zip('٠١٢٣٤٥٦٧٨٩', '0123456789'):
        t = t.replace(a, b)
    t = t.replace('ة', 'ه').replace('ى', 'ي')
    t = t.replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')
    t = t.replace('ٱ', 'ا')
    t = re.sub(r'[^0-9A-Za-z؀-ۿ\s]', ' ', t)
    words = [w.rstrip('ا') for w in t.split()]
    return ' ' + ' '.join(words).lower() + ' '


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--strict', action='store_true', help='تُعامل التحذيرات كإخفاقات')
    args = ap.parse_args()

    R = Report()
    print('=' * 72)
    print('فاحص حزمة كراستي — ' + os.path.basename(PKG))
    print('=' * 72)

    paths = {f: os.path.join(PKG, f) for f in MD_FILES}
    paths[REGISTRY] = os.path.join(PKG, REGISTRY)
    missing = [f for f, p in paths.items() if not os.path.exists(p)]
    if missing:
        R.fail('ملفات مفقودة: ' + ', '.join(missing))
        return 1

    # ── 1) JSON ──
    try:
        reg = json.load(io.open(paths[REGISTRY], encoding='utf-8'))
    except Exception as exc:                                   # noqa: BLE001
        R.fail('السجل الآلي غير صالح: %s' % exc)
        return 1
    R.ok('السجل الآلي JSON صالح')

    # ── 2) العدادات ──
    for key, exp in EXPECTED.items():
        R.expect(len(reg.get(key, [])) == exp,
                 '%s = %d' % (key, len(reg.get(key, []))),
                 '%s = %d (المتوقع %d)' % (key, len(reg.get(key, [])), exp))

    # ── 3) الأحكام ──
    verdicts: dict[str, int] = defaultdict(int)
    for src in reg['sources']:
        verdicts[src.get('case_verdict')] += 1
    allowed = {'verified', 'partial', 'unverified', 'error'}
    R.expect(set(verdicts) <= allowed,
             'أحكام المصادر: ' + ', '.join('%s=%d' % kv for kv in sorted(verdicts.items())),
             'حكم غير معروف: %s' % (set(verdicts) - allowed))
    R.expect('unverified' not in verdicts,
             'صفر مصدر unverified',
             'يوجد %d مصدر unverified' % verdicts.get('unverified', 0))
    for src in reg['sources']:
        if src.get('case_verdict') != 'verified' and not src.get('warnings'):
            R.fail('مصدر غير verified بلا سبب مكتوب: %s' % src['id'])

    # ── 4) السلامة البنيوية ──
    ids = [s['id'] for s in reg['sources']]
    R.expect(len(ids) == len(set(ids)), 'معرّفات المصادر فريدة',
             'معرّفات مكرّرة: %s' % [i for i in set(ids) if ids.count(i) > 1])
    tabs = set(reg['ux_tabs'])
    bad_tabs = [(e['n'], t) for e in reg['episodes'] for t in e.get('tabs', []) if t not in tabs]
    R.expect(not bad_tabs, 'تبويبات الحلقات صالحة', 'تبويبات غير معروفة: %s' % bad_tabs[:5])
    R.expect(sorted(e['n'] for e in reg['episodes']) == list(range(1, 46)),
             'الحلقات 1..45 كاملة', 'ترقيم الحلقات غير متصل')
    yt = [e['youtube_id'] for e in reg['episodes']]
    R.expect(len(set(yt)) == 45, '45 معرّف يوتيوب فريد', 'معرّفات يوتيوب مكرّرة')

    # ── 5) الترميز ──
    cjk = [(f, i, m.group(0)) for f, p in paths.items()
           for i, l in enumerate(read(p).split('\n'), 1) for m in CJK.finditer(l)
           if 'tools/' not in f]
    R.expect(not cjk, 'صفر CJK / U+FFFD', 'محارف تالفة: %s' % cjk[:5])

    # ── 6) شوائب التوليد ──
    lat_in = []
    glue = []
    for f, p in paths.items():
        if 'kurasati-books-deep-verification' in f:
            continue
        for i, line in enumerate(read(p).split('\n'), 1):
            clean = strip_code(line)
            for m in LATIN_IN_ARABIC.finditer(clean):
                if any(lg in m.group(0) for lg in LEGIT_MIXED):
                    continue
                lat_in.append((f, i, m.group(0)))
            for m in LATIN_GLUE.finditer(clean):
                tok = m.group(0)
                if tok.startswith('وunverified'):
                    continue
                glue.append((f, i, tok))
    R.expect(not lat_in, 'صفر كلمة عربية تحوي حروفًا لاتينية',
             'كلمات مختلطة: %s' % lat_in[:6])
    R.expect(not glue, 'صفر التصاق عربي–لاتيني', 'التصاقات: %s' % glue[:6])

    # ── 7) جدول التصحيحات ──
    # صفّ جدول التصحيحات معرَّف **بسياق جدوله**: ترويسة الجدول هي
    # «الادعاء في الملفات السابقة»؛ أو صفٌّ رباعيّ بلا ترويسة (APPENDIX).
    # ⇒ جداول `00` الأخرى (فهرس الملفات · فحوص الأداة) لها ترويسة مختلفة
    #    فلا تُحسب، ولو حملت أرقامًا في العمود الأول.
    idx = read(paths['00-الفهرس-والمنهجية.md'])
    led_lines = idx.split('\n')
    nums: list[int] = []
    cur_hdr: str | None = None
    for i, line in enumerate(led_lines):
        if not line.strip():
            continue
        if not line.lstrip().startswith('|'):
            cur_hdr = None                       # خارج أي جدول
            continue
        nxt = led_lines[i + 1].strip() if i + 1 < len(led_lines) else ''
        if nxt.startswith('|') and set(nxt.replace('|', '').replace(' ', '')) <= set('-:'):
            cells = [c.strip() for c in line.strip('|').split('|')]
            cur_hdr = cells
            continue
        m = re.match(r'^\|\s*(\d+)\s*\|', line)
        if not m:
            continue
        if cur_hdr is not None:
            if any(c.strip() == 'الادعاء في الملفات السابقة' for c in cur_hdr):
                nums.append(int(m.group(1)))
            continue
        if len(line.strip().strip('|').split('|')) >= 4:
            nums.append(int(m.group(1)))         # صفّ ملحق بلا ترويسة
    R.expect(nums == list(range(1, LEDGER_LAST + 1)),
             'جدول التصحيحات متصل 1..%d (%d صفًّا)' % (LEDGER_LAST, len(nums)),
             'جدول التصحيحات غير متصل (عدد الصفوف %d · الأرقام %s)'
             % (len(nums), (nums[:6] + ['…'] + nums[-4:]) if nums else []))

    # ── 8) حضور الحلقات ──
    for f in ('05-الحلقات-45-حلقة-بحلقة.md', 'Kurasati Master 45 Episodes All Sources Compendium.md'):
        txt = read(paths[f])
        absent = [e['n'] for e in reg['episodes'] if e['youtube_id'] not in txt]
        R.expect(not absent, '%s: 45/45 معرّف' % f[:32],
                 '%s: مفقود %s' % (f[:32], absent))

    # ── 9) جداول Markdown ──
    bad_tables = []
    for f, p in paths.items():
        if not f.endswith('.md'):
            continue
        lines = read(p).split('\n')
        for i, l in enumerate(lines):
            nxt = lines[i + 1].strip() if i + 1 < len(lines) else ''
            if l.lstrip().startswith('|') and nxt.startswith('|') \
               and set(nxt.replace('|', '').replace(' ', '')) <= set('-:') \
               and l.count('|') != nxt.count('|'):
                bad_tables.append((f, i + 1))
    R.expect(not bad_tables, 'جداول Markdown سليمة البنية', 'جداول مكسورة: %s' % bad_tables[:6])

    # ── 10) المراجع الداخلية ──
    names = {f for f in MD_FILES}
    broken = []
    for f, p in paths.items():
        if not f.endswith('.md'):
            continue
        for m in re.finditer(r'`(0\d)-([^`]+?\.md)`', read(p)):
            if m.group(1) + '-' + m.group(2) not in names:
                broken.append((f, m.group(0)))
    R.expect(not broken, 'المراجع الداخلية سليمة', 'مراجع مكسورة: %s' % broken[:6])

    # ── 11) التقاطس: ISBN ──
    # (أ) في السجل: لا يجوز أن يحمل ISBN واحد أكثر من عنوان كتاب.
    reg_isbn: dict[str, set[str]] = defaultdict(set)
    for src in reg['sources']:
        code = re.sub(r'[\s\-]', '', str(src.get('isbn') or ''))
        if len(code) >= 10:
            reg_isbn[code].add((src.get('title_ar') or src.get('title_en') or src['id']).strip())
    reg_clash = {k: v for k, v in reg_isbn.items() if len(v) > 1}
    R.expect(not reg_clash, 'كل ISBN في السجل يعود إلى عنوان واحد',
             'ISBN في السجل منسوب إلى أكثر من عنوان: %s' % {k: sorted(v) for k, v in list(reg_clash.items())[:5]})

    # (ب) في ملفات الفهرس (01/02/03): عنوان المقطع الحاوي لـISBN
    #     يجب أن يوافق عنوان السجل الذي يحمل ذلك ISBN.
    CATALOG = ['01-الكتب-التراثية-الشرعية.md', '02-الأعمال-العربية-المعاصرة.md',
               '03-الكتب-والدراسات-الغربية.md']
    reg_title_by_isbn: dict[str, set[str]] = defaultdict(set)
    for src in reg['sources']:
        code = re.sub(r'[\s\-]', '', str(src.get('isbn') or ''))
        if len(code) >= 10:
            for t in (src.get('title_ar'), src.get('title_en')):
                if t:
                    reg_title_by_isbn[code].add(t.strip())
    isbn_mismatch = []
    for f in CATALOG:
        head = ''
        for i, line in enumerate(read(paths[f]).split('\n')):
            h = re.match(r'^#{1,4}\s+(.+?)\s*$', line)
            if h:
                head = h.group(1)
            if any(mark in line for mark in ATTRIBUTION_MARKERS):
                continue                      # سطر تصحيح مقصود
            in_ledger = line.lstrip().startswith('|') and len(line.split('|')) > 3 \
                and line.split('|')[1].strip().isdigit()
            if in_ledger:
                continue                      # جدول تصحيح/مدّعيات
            for m in ISBN_RE.finditer(line):
                code = re.sub(r'[\s\-]', '', m.group(1))
                if code not in reg_title_by_isbn:
                    continue
                got = norm(re.sub(r'^\d+(?:\.\d+)*[.)]?\s*', '', head)).strip()
                wants = [norm(t).strip() for t in reg_title_by_isbn[code]]
                line_n = norm(line)

                def same_book(a: str, b: str) -> bool:
                    if not a or not b:
                        return False
                    if a in b or b in a:
                        return True
                    n = min(len(a), len(b), 14)
                    return n >= 8 and a[:n] == b[:n]

                if any(same_book(w, got) or same_book(w, line_n) for w in wants):
                    continue
                isbn_mismatch.append((f, i + 1, code, head[:60], sorted(reg_title_by_isbn[code])[0][:40]))
    R.expect(not isbn_mismatch, 'لا ISBN في الفهارس يخالف عنوانه في السجل',
             'ISBN يخالف عنوانه في السجل (%d): %s' % (len(isbn_mismatch), isbn_mismatch[:5]))

    # ── 12) التقاطس: تكرار رقم المقطع ──
    dup_sections = []
    for f in MD_FILES:
        seen: dict[str, str] = {}
        parent = ''
        for line in read(paths[f]).split('\n'):
            top = re.match(r'^#\s+(.+?)\s*$', line)
            if top:
                parent = top.group(1)
            m = ANY_NUM_HEAD.match(line)
            if not m:
                continue
            num, title = m.group(2).rstrip('.)'), norm(m.group(3))
            key = parent + '||' + num
            if key in seen and seen[key] != title:
                dup_sections.append((f, num, seen[key], title))
            seen.setdefault(key, title)
    R.expect(not dup_sections, 'لا تكرار في أرقام المقاطع',
             'مقطع مكرّر بعنوانين: %s' % dup_sections[:5])

    # ── 13) مطابقة الصفحات: السجل ↔ الملفات ──
    # كل مصدر له «عدد صفحات» في السجل؛ يجب أن يظهر الرقم نفسه في الملف
    # الذي يذكر عنوان الكتاب — وإلا فإما أن السجل خاطئ أو أن الملف خاطئ.
    page_issues = []
    page_checked = 0
    for src in reg['sources']:
        pages = src.get('pages')
        title = src.get('title_ar') or src.get('title_en') or ''
        if not pages or len(title) < 8:
            continue
        key = norm(title).strip()
        hits = []
        for f in ('01-الكتب-التراثية-الشرعية.md', '02-الأعمال-العربية-المعاصرة.md',
                  '03-الكتب-والدراسات-الغربية.md'):
            # ملفات الفهرس فقط: فيها بيانات الكتب الموثَّقة
            lines = read(paths[f]).split('\n')
            for i, line in enumerate(lines):
                if key not in norm(line):
                    continue
                if line.lstrip().startswith('|') and len(line.split('|')) > 3 \
                        and line.split('|')[1].strip().isdigit():
                    continue                  # صف في جدول تصحيح
                hits.append((f, i, line))
        if not hits:
            continue
        page_checked += 1
        ok_any = False
        for f, i, line in hits:
            window = [line]
            for j in range(i + 1, min(i + 8, len(read(paths[f]).split('\n')))):
                nxt = read(paths[f]).split('\n')[j]
                if not nxt.strip():
                    break
                window.append(nxt)
            blob = norm('\n'.join(window))
            digits = {int(t.replace(',', '')) for t in re.findall(r'\d[\d,]*', blob)}
            if pages in digits:
                ok_any = True
                break
        if not ok_any:
            page_issues.append((src['id'], src.get('title_ar', '')[:40], pages,
                                hits[0][0], hits[0][2].strip()[:80]))
    R.expect(not page_issues,
             'أرقام الصفحات متّسقة بين السجل والملفات (%d مصدرًا مُتحقَّقًا)' % page_checked,
             'صفحات غير متطابقة (%d): %s' % (len(page_issues), page_issues[:5]))

    # ── 14) وسم الادعاءات المرفوضة + سبب كل ⚪ ──
    unmarked = []
    bare = []
    for f in MD_FILES:
        for i, line in enumerate(read(paths[f]).split('\n'), 1):
            if any(p in line for p in ('النبرة الدافئة', 'زرّ بسّطهالي', 'زر «بسّطهالي»')) \
               and not any(t in line for t in MARK_DELETE):
                unmarked.append((f, i))
            if '⚪' not in line:
                continue
            is_ledger = line.lstrip().startswith('|') and len(line.split('|')) > 3 \
                and line.split('|')[1].strip().isdigit()
            if is_ledger or any(k in line for k in MARK_PALE):
                continue
            if line.lstrip().startswith('>') or 'النطاق' in line:
                continue                      # سطر وصف النطاق لا حكمًا
            bare.append((f, i, line.strip()[:90]))
    R.expect(not unmarked, 'صفر ادعاء مرفوض بلا وسم حذف', 'ادعاءات بلا وسم: %s' % unmarked[:6])
    R.expect(not bare, 'صفر ⚪ بلا سبب مكتوب', '⚪ بلا سبب: %s' % bare[:6])

    # ── 15) بنية ملف الجرد الشامل ──
    inv_f = '11-جرد-أفكار-UX-الشامل.md'
    inv = read(paths[inv_f])
    inv_rows: list[tuple[str, list[str]]] = []
    for line in inv.split('\n'):
        m = re.match(r'^\|\s*(\d+\.\d+)\s*\|(.*)$', line)
        if m:
            inv_rows.append((m.group(1), [c.strip() for c in line.strip('|').split('|')]))
    idea_rows = [(n, c) for n, c in inv_rows if len(c) >= 8]
    R.expect(len(idea_rows) >= 250,
             'ملف الجرد يحوي %d صفّ فكرة' % len(idea_rows),
             'ملف الجرد قصير (%d صفًّا)' % len(idea_rows))

    bad_cols = [(n, len(c)) for n, c in idea_rows if len(c) != 8]
    R.expect(not bad_cols, 'كل صفوف الجرد بثمانية أعمدة',
             'صفوف الجرد بأعمدة ناقصة: %s' % bad_cols[:6])

    ok_verdict = {'✅', '🟡', '❌'}
    ok_sprint = {'S1', 'S2', 'S3', 'S4', '⇄'}
    bad_verdict = [(n, c[4]) for n, c in idea_rows if c[4] not in ok_verdict]
    # بند مرفوض (❌) لا أولوية تنفيذ له ⇒ «—» مقبولة له فقط
    bad_sprint = [(n, c[6]) for n, c in idea_rows
                  if c[6] not in ok_sprint and not (c[6] == '—' and c[4] == '❌')]
    bad_state = [(n, c[7]) for n, c in idea_rows
                 if not any(c[7].replace('*', '').startswith(p) for p in
                            ('منجزة', 'جزئية', 'مقترحة', 'مطبَّقة'))]
    R.expect(not bad_verdict, 'كل صفوف الجرد تحمل حكمًا في {✅,🟡,❌}',
             'أحكام غير معروفة: %s' % bad_verdict[:6])
    R.expect(not bad_sprint, 'كل صفوف الجرد تحمل Sprint في {S1,S2,S3,S4,⇄}',
             'Sprint غير معروف: %s' % bad_sprint[:6])
    R.expect(not bad_state, 'كل صفوف الجرد تحمل حالة تنفيذ معروفة',
             'حالات غير معروفة: %s' % bad_state[:6])

    no_src = [(n, c[1][:40]) for n, c in idea_rows if len(c[3]) < 3]
    R.expect(not no_src, 'كل صفّ في الجرد له سند (لا أفكار بلا مصدر)',
             'صفوف بلا سند: %s' % no_src[:6])

    # ترقيم متصل داخل كل قسم
    sec_seen: dict[str, list[int]] = defaultdict(list)
    for n, _ in idea_rows:
        sec_seen[n.split('.')[0]].append(int(n.split('.')[1]))
    gaps = {s: sorted(v) for s, v in sec_seen.items() if sorted(v) != list(range(1, len(v) + 1))}
    R.expect(not gaps, 'ترقيم الجرد متصل داخل كل قسم (%d قسمًا)' % len(sec_seen),
             'ترقيم غير متصل: %s' % gaps)

    # ── 16) اتساق أرقام الجرد مع صفوفه الفعلية ──
    m_tot = re.search(r'\*{0,2}إجمالي بنود الجرد\*{0,2}\s*\|\s*\**(\d+)\**', inv)
    m_tbl = re.search(r'\*{0,2}[—–-] أفكار في الجداول \(§§2[–-]13\)\*{0,2}\s*\|\s*\**(\d+)\**', inv)
    m_blk = re.search(r'\*{0,2}[—–-] بنود القائمة السوداء الموسّعة \(§14\)\*{0,2}\s*\|\s*\**(\d+)\**', inv)
    m_sum = re.search(r'\|\s*\**المجموع\**\s*\|\s*\**(\d+)\**\s*\|', inv)
    real_black = len(inv_rows) - len(idea_rows)
    nums_ok = (m_tot and m_tbl and m_blk and m_sum
               and int(m_tot.group(1)) == len(inv_rows)
               and int(m_tbl.group(1)) == len(idea_rows)
               and int(m_blk.group(1)) == real_black
               and int(m_sum.group(1)) == len(idea_rows))
    R.expect(nums_ok,
             'أرقام الجرد متّسقة مع صفوفه (%d صفًّا + %d بند قائمة سوداء)'
             % (len(idea_rows), real_black),
             'أرقام الجرد غير متّسقة: %s' % {
                 'إجمالي': m_tot.group(1) if m_tot else None,
                 'جداول': m_tbl.group(1) if m_tbl else None,
                 'قائمة': m_blk.group(1) if m_blk else None,
                 'مجموع': m_sum.group(1) if m_sum else None,
                 'الفعلي': (len(inv_rows), len(idea_rows), real_black)})

    # ── 17) القائمة السوداء على نصوص التطبيق (ar + en) ──
    l10n_path = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))),
                             'lib', 'l10n', 'app_localizations.dart')
    if not os.path.exists(l10n_path):
        R.warn('ملف نصوص التطبيق غير موجود — تُخطّى فحوص الواجهة')
    else:
        app = read(l10n_path)
        l10n: dict[str, dict[str, str]] = {}
        for lang in ('ar', 'en'):
            blk = re.search(r"'%s':\s*\{(.*?)\n\s{4}\}" % lang, app, re.S)
            vals: dict[str, str] = {}
            if blk:
                for km, vm in re.findall(
                        r"'([A-Za-z0-9_]+)':\s*((?:'(?:[^'\\]|\\.)*'\s*)+)", blk.group(1)):
                    parts = re.findall(r"'((?:[^'\\]|\\.)*)'", vm)
                    vals[km] = ''.join(parts)
            l10n[lang] = vals

        # استثناءات مشروعة: نمط محظور يُسمح به إذا اكتملت صيغته المعتمدة
        BANNED_ALLOWED_IF = {
            '66 يومًا': {
                'ar': ['وسيط', '39 من 96', '18', '254'],
                'en': ['median', '39 of 96', '18', '254'],
            },
        }

        def has_all(text: str, tokens: list[str]) -> bool:
            for tok in tokens:
                if re.fullmatch(r'\d+', tok):
                    if not re.search(r'(?<!\d)' + tok + r'(?!\d)', text):
                        return False
                elif tok not in text:
                    return False
            return True

        app_hits = []
        for b in reg['banned_strings']:
            pat = b['pattern']
            np_ = norm_app(pat).strip()
            if not np_:
                continue
            for lang in ('ar', 'en'):
                for key, val in l10n.get(lang, {}).items():
                    nv = norm_app(val)
                    if not re.search(r'(?<![\w\u0600-\u06FF])' + re.escape(np_) +
                                     r'(?![\w\u0600-\u06FF])', nv):
                        continue
                    allow = BANNED_ALLOWED_IF.get(pat, {}).get(lang)
                    if allow and has_all(nv, allow):
                        continue          # الصيغة المعتمدة (وسيط + 39 من 96 + المدى)
                    app_hits.append((lang, key, pat, val[:70]))
        R.expect(not app_hits,
                 'صفر مخالفة للقائمة السوداء في نصوص التطبيق (%d نصًّا عربيًّا)'
                 % len(l10n.get('ar', {})),
                 'مخالفات في نصوص التطبيق (%d): %s' % (len(app_hits), app_hits[:5]))

        # ── 18) R14 — صيغة «66 يومًا» في التطبيق ──
        r14 = []
        for lang, ctx in (('ar', ['وسيط', '39 من 96', '18', '254']),
                          ('en', ['median', '39 of 96', '18', '254'])):
            for key, val in l10n.get(lang, {}).items():
                nv = norm_app(val)
                if not re.search(r'(?<!\d)66(?!\d)', nv):
                    continue
                if not has_all(nv, ctx):
                    r14.append((lang, key, val[:90]))
        R.expect(not r14, 'R14: كل ذكر لـ 66 يومًا يحمل صيغة الوسيط كاملة',
                 'R14 مخالف: %s' % r14[:4])

        # ── 19) R16 — وسم الحلقة 2 ──
        r16 = []
        LOOP2 = ['فإذا فرغت', 'الشيطان يعدك', 'العجز والكسل', 'اشحنفسك',
                 'explain like i am five', 'obsidian', 'para']
        for lang in ('ar', 'en'):
            for key, val in l10n.get(lang, {}).items():
                nv = norm_app(val)
                if not any(norm_app(m).strip() in nv for m in LOOP2 if norm_app(m).strip()):
                    continue
                if 'حلقة هندسية' not in nv and 'engineering episode' not in nv:
                    r16.append((lang, key, val[:90]))
        R.expect(not r16, 'R16: كل نصّ من الحلقة 2 يحمل وسم «من حلقة هندسية»',
                 'R16 مخالف: %s' % r16[:4])

        # ── 20) قواعد UX الملزمة على نصوص التطبيق ──
        FORBIDDEN_APP = [
            ('ar', 'أنت مريض'), ('ar', 'أنت ضحية'), ('ar', 'أنت منافق'),
            ('ar', 'انكسر عدادك'), ('ar', 'عندك burnout'), ('ar', 'الرحمة تعالج'),
            ('ar', 'عشرون سنة'), ('ar', 'وثمانين بالمئة'),
            ('en', 'you are sick'), ('en', 'you are a victim'),
            ('en', 'you are a hypocrite'), ('en', 'streak lost'),
            ('en', 'you have burnout'), ('en', 'self-compassion cures'),
            ('en', '21 days'), ('en', '91 days'),
        ]
        rule_hits = []
        for lang, phrase in FORBIDDEN_APP:
            np_ = norm_app(phrase).strip()
            if not np_:
                continue
            for key, val in l10n.get(lang, {}).items():
                if re.search(r'(?<![\w\u0600-\u06FF])' + re.escape(np_) +
                             r'(?![\w\u0600-\u06FF])', norm_app(val)):
                    rule_hits.append((lang, key, phrase))
        R.expect(not rule_hits, 'قواعد UX الملزمة غير مخروضة في نصوص التطبيق',
                 'خرق لقواعد UX في التطبيق: %s' % rule_hits[:5])

    print('=' * 72)
    status = 'ALL GREEN ✅' if not R.failures else '%d إخفاق ❌' % len(R.failures)
    if R.warnings:
        status += ' · %d تحذير' % len(R.warnings)
    print('النتيجة:', status, '·', R.checks, 'فحصًا')
    print('=' * 72)

    if R.failures:
        return 1
    if args.strict and R.warnings:
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
