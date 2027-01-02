#!/usr/bin/env bash
# Fetches and prepares the coach's Egyptian voices for the app:
#   build/coach-voice/src      the makers' code and the espeak-ng fork's source
#   build/coach-voice/assets   what goes in the APK, as assets/voice.zip (without
#                              voice.onnx: the app downloads it once, if wanted,
#                              from the makers' page at this same revision)
#   build/coach-voice/python   the makers' Python, untouched
# The files are checked against fixed sums; the build stops if one is different.
#
# tiny-voca-neural-egyptian-code-switching by Oddadmix (Apache-2.0), made with
# an espeak-ng fork (GPL-3.0, run as a program of its own) and CMUdict (BSD).
set -euo pipefail
repo=https://huggingface.co/oddadmix/tiny-voca-neural-egyptian-code-switching
rev=608ae27657690b44f18559a44f68b743e7c5604e
here=$(cd "$(dirname "$0")" && pwd)
out=$here/../../../build/coach-voice
stamp="$rev $(cat "$here/build_voice.sh" "$here/build_lexicon.py" | sha256sum)"
[ "$(cat "$out/stamp" 2>/dev/null)" = "$stamp" ] && exit 0
rm -rf "$out" && mkdir -p "$out" && out=$(cd "$out" && pwd) && cd "$out"

get() { # file, sha256
  curl -fsSL --retry 6 --retry-delay 10 --retry-all-errors -o "$1" "$repo/resolve/$rev/$1"
  echo "$2  $1" | sha256sum -c --quiet
}
git init -q repo
for try in 1 2 3 4 5; do
  GIT_LFS_SKIP_SMUDGE=1 git -C repo fetch -q --depth 1 "$repo" "$rev" && break || sleep $((try * 10))
done
GIT_LFS_SKIP_SMUDGE=1 git -C repo -c advice.detachedHead=false checkout -q "$rev"
get espeak-ng-arz.tar.gz d6d1c6444acd0263b2aebcebf87fe516e3a8708fed012af8607ecb8044e9030f

# The reading program, built here once to make its Egyptian dictionary.
mkdir -p src/espeak-ng
tar xzf espeak-ng-arz.tar.gz -C src/espeak-ng
cmake -S src/espeak-ng -B src/espeak-ng/build -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
  -DUSE_MBROLA=OFF -DUSE_LIBSONIC=OFF -DUSE_LIBPCAUDIO=OFF -DUSE_ASYNC=OFF > espeak.log
cmake --build src/espeak-ng/build -j"$(nproc)" >> espeak.log 2>&1 || { tail -30 espeak.log; exit 1; }

pack=pack
mkdir -p $pack/espeak-ng-data/lang/sem $pack/english assets
(cd src/espeak-ng/build/espeak-ng-data && cp phontab phonindex phondata intonations arz_dict "$out/$pack/espeak-ng-data/" &&
  cp lang/sem/arz "$out/$pack/espeak-ng-data/lang/sem/")
XDG_CACHE_HOME=$out/cache python3 "$here/build_lexicon.py" repo/code src/espeak-ng $pack/lexicon.db
cp repo/phonemizer/{align,homographs,lexicon}.json repo/phonemizer/lexicon.tsv repo/phonemizer/LICENSE.* $pack/english/
(cd $pack && zip -q -r -9 -X ../assets/voice.zip .)

mkdir -p python/tiny_voca
cp -r repo/code/arz_frontend repo/code/dizione python/
cp repo/code/tiny_voca/text.py python/tiny_voca/
touch python/tiny_voca/__init__.py
cp repo/LICENSE python/arz_frontend/

rm -rf repo cache $pack espeak-ng-arz.tar.gz src/espeak-ng/build
echo "$stamp" > stamp
du -sh assets/voice.zip  # the part that stays in the APK
