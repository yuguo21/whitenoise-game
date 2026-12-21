#!/usr/bin/env bash
# 导出「轻量版」APK：只内置前 10 个手工场景的音频，其余 115 个场景的音频移出工程不打包
# 移出的目录放在工程外的临时目录，导出结束后（无论成功失败）都会移回原位
# 用法：tools/export_lite.sh [输出APK路径，默认 build/whitenoise_lite.apk]
set -euo pipefail

GODOT="${GODOT:-/home/user/.local/bin/godot}"
PROJECT="${PROJECT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
OUT_APK="${1:-build/whitenoise_lite.apk}"
case "$OUT_APK" in
  /*) ;;
  *) OUT_APK="$PROJECT/$OUT_APK" ;;
esac

export JAVA_HOME="${JAVA_HOME:-/home/user/.local/opt/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-/home/user/android-sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$JAVA_HOME/bin:$PATH"

# 读取 audio_packs.json 里的外部音频包列表和内置列表
mapfile -t external < <(python3 - "$PROJECT/data/audio_packs.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
for name in d['packs'].keys():
    print(name)
PY
)
mapfile -t bundled < <(python3 - "$PROJECT/data/audio_packs.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
for name in d['bundled']:
    print(name)
PY
)
if [ "${#external[@]}" -eq 0 ]; then
  echo 'audio_packs.json 里没有外部音频包列表，请先运行 tools/build_audio_packs.py' >&2
  exit 1
fi

stage="$(dirname "$PROJECT")/_audio_lite_excluded"
if [ -d "$stage" ] && [ -n "$(ls -A "$stage" 2>/dev/null)" ]; then
  echo "临时目录非空，可能上次导出未恢复，请先检查：$stage" >&2
  exit 1
fi
mkdir -p "$stage" "$(dirname "$OUT_APK")"

moved=()
restore() {
  local code=$?
  for d in "${moved[@]}"; do
    if [ ! -e "$PROJECT/audio/$d" ]; then
      mv "$stage/$d" "$PROJECT/audio/$d"
    fi
  done
  if [ -d "$stage" ] && [ -z "$(ls -A "$stage" 2>/dev/null)" ]; then
    rmdir "$stage" 2>/dev/null || true
  fi
  local remain
  remain=$(find "$PROJECT/audio" -mindepth 1 -maxdepth 1 -type d | wc -l)
  echo "已移回音频目录，当前 audio 目录数：$remain"
  exit "$code"
}
trap restore EXIT

for d in "${external[@]}"; do
  src="$PROJECT/audio/$d"
  if [ -d "$src" ]; then
    mv "$src" "$stage/$d"
    moved+=("$d")
  fi
done

remain=$(find "$PROJECT/audio" -mindepth 1 -maxdepth 1 -type d | wc -l)
if [ "$remain" -ne "${#bundled[@]}" ]; then
  echo "音频目录数量异常：剩下 $remain 个，应为 ${#bundled[@]} 个内置目录" >&2
  exit 1
fi

echo "已移出 ${#moved[@]} 个外部音频目录，剩余 $remain 个内置目录，开始导出轻量版 APK..."
rm -f "$OUT_APK"
set +e
"$GODOT" --headless --path "$PROJECT" --export-debug Android "$OUT_APK"
code=$?
set -e
if [ "$code" -ne 0 ] || [ ! -f "$OUT_APK" ]; then
  echo "导出失败，退出码 $code" >&2
  exit 1
fi
mb=$(python3 -c "import os,sys; print(round(os.path.getsize(sys.argv[1])/1048576, 1))" "$OUT_APK")
echo "导出成功：$OUT_APK（${mb} MB）"