# -*- coding: utf-8 -*-
"""生成轻量版 APK 的“外部音频包”清单 data/audio_packs.json

轻量版 APK 只内置前 10 个手工场景的音频（92.9MB），其余 115 个场景的音频
（Cinematic East + 114 个通用世界，约 1551MB）不进 APK，首次进入对应场景时
由 App 从 GitHub 仓库按文件 HTTPS 下载到 user://audio_ext/<DIR>/。

清单内容：
  bases   下载地址前缀列表（按顺序尝试；每个前缀后接 /audio/<DIR>/<file>）
  bundled 内置在轻量 APK 里的音频目录
  packs   { 目录: { bytes, files: [[文件名, 字节数], ...] } }
  scenes  { 场景 res 路径: 音频目录 }
"""
import os
import re
import json

ROOT = r"D:\WorkSpace\myNoise"
GAME = os.path.join(ROOT, "game2d")
AUDIO = os.path.join(GAME, "audio")
DATA = os.path.join(GAME, "data")

# 前 10 个手工场景（开始菜单第 1~10 项）的音频目录：打进轻量 APK
BUNDLED = [
    "THUNDER", "INTERGALACTIC", "ISOCHRONIC", "BUDDHIST", "FIREWORKS",
    "DUNGEON", "BERBER", "AUTUMN", "FORTRESS", "DARKSEAS",
]

REPO = "yuguo21/whitenoise-game"
RAW = "https://raw.githubusercontent.com/%s/main" % REPO
BASES = [
    "https://gh-proxy.org/" + RAW,
    RAW,
    "https://cdn.jsdelivr.net/gh/%s@main" % REPO,
]


def dirs_of_cfg(cfg):
    out = []
    for k in ("a", "b"):
        for p in cfg.get(k, []):
            m = re.match(r"res://audio/([^/]+)/", p)
            if m and m.group(1) not in out:
                out.append(m.group(1))
    return out


def main():
    packs = {}
    scenes = {}
    all_dirs = sorted(d for d in os.listdir(AUDIO) if os.path.isdir(os.path.join(AUDIO, d)))
    external = [d for d in all_dirs if d not in BUNDLED]
    for d in external:
        files = []
        total = 0
        for name in sorted(os.listdir(os.path.join(AUDIO, d))):
            if not name.endswith(".ogg"):
                continue
            size = os.path.getsize(os.path.join(AUDIO, d, name))
            files.append([name, size])
            total += size
        packs[d] = {"bytes": total, "files": files}

    # 场景 → 音频目录：data/nw_<id>.json ↔ nw_<id>.tscn；cinematic.json ↔ cinematic.tscn
    for fn in sorted(os.listdir(DATA)):
        if not fn.endswith(".json"):
            continue
        stem = fn[:-5]
        if not (stem == "cinematic" or (stem.startswith("nw_") and stem != "nw_index")):
            continue
        with open(os.path.join(DATA, fn), "r", encoding="utf-8") as f:
            j = json.load(f)
        if not isinstance(j, dict):
            raise SystemExit("配置格式不对: %s" % fn)
        audio_cfg = j.get("audio", j)
        dirs = [d for d in dirs_of_cfg(audio_cfg) if d in packs]
        if len(dirs) != 1:
            raise SystemExit("无法确定音频目录: %s -> %s" % (fn, dirs))
        scenes["res://%s.tscn" % stem] = dirs[0]

    missing_scenes = sorted(set(packs) - set(scenes.values()))
    missing_packs = sorted(set(scenes.values()) - set(packs))
    if missing_scenes or missing_packs:
        raise SystemExit("映射不完整: 无场景的目录=%s 无目录的场景=%s" % (missing_scenes, missing_packs))

    out = {
        "version": 1,
        "bases": BASES,
        "bundled": BUNDLED,
        "packs": packs,
        "scenes": scenes,
    }
    path = os.path.join(DATA, "audio_packs.json")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, ensure_ascii=False, indent=0)
    total_mb = sum(p["bytes"] for p in packs.values()) / 1048576.0
    print("已写入 %s" % path)
    print("内置 %d 个目录，外部包 %d 个目录（%.1f MB），场景映射 %d 条" % (
        len(BUNDLED), len(packs), total_mb, len(scenes)))


if __name__ == "__main__":
    main()