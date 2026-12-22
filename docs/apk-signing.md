# توقيع التطبيق (APK signing)

كل نسخة APK لازم تتوقّع بنفس المفتاح، وإلا الموبايل يرفض يثبّتها فوق القديمة.
المفتاح محفوظ في GitHub Secrets بس، ومعاه نسخة احتياطية عندك. مش في الكود ولا في الكاش.

| Secret | القيمة |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | ملف المفتاح متحوّل لنص base64 |
| `ANDROID_KEYSTORE_PASSWORD` | باسورد المفتاح |

- الفرعين `main` و `local-coach` بيوقّعوا بنفس المفتاح.
- لو secret ناقص أو غلط، البناء بيقف ويقول المشكلة فين.
- الـ pull requests مابتاخدش المفتاح. نسختها للتجربة بس، ومش هتتثبّت فوق التطبيق الأصلي.
- **لو ضاع المفتاح أو الباسورد، مفيش طريقة ترجّعهم**، وكل الناس هتحتاج تمسح التطبيق وتثبّته من جديد.
- ماتبعتش الملف ولا الباسورد لأي حد، ولا في أي شات.

## عمل المفتاح (مرة واحدة، على ويندوز)

افتح PowerShell والصق السطور دي:

```powershell
$dir = "$HOME\Documents\muslim-leader-key"
New-Item -ItemType Directory -Force $dir | Out-Null
$kt = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $kt) { $kt = Get-ChildItem "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe","C:\Program Files\Eclipse Adoptium\*\bin\keytool.exe","C:\Program Files\Java\*\bin\keytool.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }
if ($kt) { "OK: $kt" } else { "keytool not found" }
```

لو طلع `keytool not found`، نزّل Java بالأمر ده، وبعدين افتح PowerShell من جديد والصق السطور اللي فوق تاني:

```powershell
winget install EclipseAdoptium.Temurin.17.JRE
```

بعد كده اعمل المفتاح. هيطلب باسورد جديد مرتين (الحروف مش هتظهر وإنت بتكتب):

```powershell
& $kt -genkeypair -keystore "$dir\release.keystore" -storetype PKCS12 -alias muslimleader -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Muslim Leader"
```

استعمل باسورد طويل من حروف إنجليزي وأرقام بس.

**النسخة الاحتياطية:** احفظ الباسورد في برنامج باسوردات، وانسخ ملف `release.keystore` على مكان تاني زي فلاشة.

## إضافة المفتاح في GitHub

1. انسخ المفتاح كنص:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$dir\release.keystore")) | Set-Clipboard
   ```

2. افتح [صفحة الـ secrets](https://github.com/marwanabdulhady-gif/muslim-tracker/settings/secrets/actions) واضغط **New repository secret**.
3. الاسم `ANDROID_KEYSTORE_BASE64`، والصق النص في القيمة، واحفظ.
4. اعمل secret تاني اسمه `ANDROID_KEYSTORE_PASSWORD` وفيه الباسورد.
5. امسح المنسوخ: `Set-Clipboard " "`. ولو سجل الحافظة (Win+V) شغال، امسحه من هناك كمان.
