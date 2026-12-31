#!/usr/bin/env python3
"""Odak HUD native KDE Plasma 6 system bridge (stdlib only).

Provides safe JSON endpoints for Dashboard cards:
  stats                         -> CPU/GPU/RAM/Swap/Disk/Net metrics
  media                         -> Active MPRIS player state
  media-cmd <action>            -> playpause|next|prev|shuffle|loop
  audio                         -> PipeWire/PulseAudio sinks, sources, apps
  audio-vol <kind> <id> <pct>   -> Set sink|source|app volume (0-150)
  audio-mute <kind> <id>        -> Toggle mute for sink|source|app
  power                         -> Backlights, Night Light, Color scheme
  power-bright <id> <pct>       -> Set display/backlight brightness (5-100)
  power-night <toggle>          -> Toggle KWin Night Light inhibit
  power-theme <dark|light>      -> Switch Breeze Dark / Light scheme
  kdeconnect                    -> Paired/reachable KDE Connect devices
  kdeconnect-ring <device_id>   -> Ring phone via Find My Phone
  launch <key>                  -> Launch whitelisted KDE tool
"""

import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

PREV_FILE = "/tmp/odak-hud-sys-prev.json"


def run_cmd(args, timeout=2.5):
    try:
        res = subprocess.run(
            args,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=timeout,
            check=False,
        )
        return res.returncode, res.stdout.strip()
    except Exception:
        return 1, ""


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            return f.read().strip()
    except Exception:
        return ""


def read_int(path):
    s = read_text(path)
    try:
        return int(s)
    except Exception:
        return None


def find_dbus_tool():
    for tool in ("qdbus6", "qdbus", "qdbus-qt6"):
        if shutil.which(tool):
            return tool
    return ""


def cmd_stats():
    now = time.time()
    prev = {}
    try:
        with open(PREV_FILE, "r", encoding="utf-8") as f:
            prev = json.load(f)
    except Exception:
        prev = {}

    # 1. CPU usage (/proc/stat)
    cpu_pct = 0.0
    stat_line = ""
    try:
        with open("/proc/stat", "r", encoding="utf-8") as f:
            stat_line = f.readline().strip()
    except Exception:
        stat_line = ""
    cpu_vals = [int(x) for x in stat_line.split()[1:]] if stat_line.startswith("cpu ") else []
    if len(cpu_vals) >= 4:
        idle = cpu_vals[3] + (cpu_vals[4] if len(cpu_vals) > 4 else 0)
        total = sum(cpu_vals)
        p_idle = prev.get("cpu_idle")
        p_total = prev.get("cpu_total")
        if p_total is not None and total > p_total:
            dt = total - p_total
            di = idle - p_idle
            cpu_pct = max(0.0, min(100.0, ((dt - di) / dt) * 100.0))
        prev["cpu_idle"] = idle
        prev["cpu_total"] = total

    # 2. CPU frequency (GHz)
    freqs = []
    for p in glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq"):
        v = read_int(p)
        if v and v > 0:
            freqs.append(v / 1_000_000.0)
    if not freqs:
        for line in read_text("/proc/cpuinfo").splitlines():
            if line.lower().startswith("cpu mhz"):
                try:
                    freqs.append(float(line.split(":", 1)[1].strip()) / 1000.0)
                except Exception:
                    pass
    cpu_freq_ghz = round(sum(freqs) / len(freqs), 2) if freqs else 0.0

    # 3. Temperatures (hwmon)
    cpu_temp = 0.0
    cpu_temp_fallback = 0.0
    gpu_temp = 0.0
    gpu_pct = None
    gpu_freq_mhz = 0

    for hdir in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        name = read_text(os.path.join(hdir, "name")).lower()
        t_paths = sorted(glob.glob(os.path.join(hdir, "temp*_input")))
        for tp in t_paths:
            raw = read_int(tp)
            if raw is None or raw <= 0 or raw > 150000:
                continue
            deg = raw / 1000.0
            label = read_text(tp.replace("_input", "_label")).lower()
            if name in ("k10temp", "zenpower", "coretemp", "cpu_thermal", "acpitz"):
                if "tctl" in label or "package" in label or "tdie" in label or cpu_temp == 0.0:
                    cpu_temp = deg
            elif name in ("amdgpu", "nvidia", "nouveau", "i915", "xe"):
                if "edge" in label or "junction" in label or gpu_temp == 0.0:
                    gpu_temp = deg
            elif cpu_temp_fallback == 0.0:
                cpu_temp_fallback = deg

    if cpu_temp == 0.0:
        for tp in sorted(glob.glob("/sys/class/thermal/thermal_zone*/temp")):
            raw = read_int(tp)
            if raw and 0 < raw < 150000:
                cpu_temp = raw / 1000.0
                break
    if cpu_temp == 0.0:
        cpu_temp = cpu_temp_fallback

    # 4. GPU usage & freq (sysfs DRM + nvidia-smi fallback)
    for bp in sorted(glob.glob("/sys/class/drm/card[0-9]*/device/gpu_busy_percent")):
        v = read_int(bp)
        if v is not None:
            gpu_pct = float(max(0, min(100, v)))
            break
    for sp in sorted(glob.glob("/sys/class/drm/card[0-9]*/device/pp_dpm_sclk")):
        txt = read_text(sp)
        m = re.search(r"(\d+)\s*Mhz\s*\*", txt, re.IGNORECASE)
        if m:
            gpu_freq_mhz = int(m.group(1))
            break
    if gpu_freq_mhz == 0:
        for ip in sorted(glob.glob("/sys/class/drm/card[0-9]*/gt_cur_freq_mhz")):
            v = read_int(ip)
            if v:
                gpu_freq_mhz = v
                break
    if (gpu_pct is None or gpu_temp == 0.0 or gpu_freq_mhz == 0) and shutil.which("nvidia-smi"):
        rc, out = run_cmd(
            ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,clocks.gr", "--format=csv,noheader,nounits"],
            timeout=1.5,
        )
        if rc == 0 and out:
            parts = [p.strip() for p in out.splitlines()[0].split(",")]
            if len(parts) >= 3:
                try:
                    if gpu_pct is None:
                        gpu_pct = float(parts[0])
                    if gpu_temp == 0.0:
                        gpu_temp = float(parts[1])
                    if gpu_freq_mhz == 0:
                        gpu_freq_mhz = int(float(parts[2]))
                except Exception:
                    pass

    # 5. Memory & Swap (/proc/meminfo)
    meminfo = {}
    for line in read_text("/proc/meminfo").splitlines():
        if ":" in line:
            k, rest = line.split(":", 1)
            toks = rest.strip().split()
            if toks:
                try:
                    meminfo[k] = int(toks[0]) * 1024  # bytes
                except Exception:
                    pass
    mem_total = meminfo.get("MemTotal", 0)
    mem_avail = meminfo.get("MemAvailable", meminfo.get("MemFree", 0))
    mem_used = max(0, mem_total - mem_avail)
    mem_pct = (mem_used / mem_total * 100.0) if mem_total > 0 else 0.0

    swap_total = meminfo.get("SwapTotal", 0)
    swap_free = meminfo.get("SwapFree", 0)
    swap_used = max(0, swap_total - swap_free)
    swap_pct = (swap_used / swap_total * 100.0) if swap_total > 0 else 0.0

    # 6. Disk usage (/)
    try:
        du = shutil.disk_usage("/")
        disk_total = du.total
        disk_used = du.used
        disk_pct = (du.used / du.total * 100.0) if du.total > 0 else 0.0
    except Exception:
        disk_total = disk_used = 0
        disk_pct = 0.0

    # 7. Network (/proc/net/dev)
    rx_total = 0
    tx_total = 0
    for line in read_text("/proc/net/dev").splitlines()[2:]:
        if ":" not in line:
            continue
        iface, data = line.split(":", 1)
        iface = iface.strip()
        if iface == "lo" or iface.startswith("docker") or iface.startswith("veth") or iface.startswith("virbr"):
            continue
        fields = data.split()
        if len(fields) >= 9:
            try:
                rx_total += int(fields[0])
                tx_total += int(fields[8])
            except Exception:
                pass

    p_ts = prev.get("ts")
    p_rx = prev.get("rx")
    p_tx = prev.get("tx")
    dl_bps = 0.0
    ul_bps = 0.0
    if p_ts is not None and now > p_ts and p_rx is not None and rx_total >= p_rx:
        dt = max(0.2, now - p_ts)
        dl_bps = (rx_total - p_rx) / dt
        ul_bps = max(0.0, (tx_total - p_tx) / dt) if p_tx is not None else 0.0

    prev["ts"] = now
    prev["rx"] = rx_total
    prev["tx"] = tx_total
    try:
        with open(PREV_FILE, "w", encoding="utf-8") as f:
            json.dump(prev, f)
    except Exception:
        pass

    return {
        "ok": True,
        "cpuPct": round(cpu_pct, 1),
        "cpuTemp": round(cpu_temp, 1),
        "cpuFreqGhz": round(cpu_freq_ghz, 2),
        "gpuPct": round(gpu_pct if gpu_pct is not None else 0.0, 1),
        "gpuTemp": round(gpu_temp, 1),
        "gpuFreqMhz": int(gpu_freq_mhz),
        "gpuAvailable": gpu_pct is not None or gpu_temp > 0 or gpu_freq_mhz > 0,
        "memPct": round(mem_pct, 1),
        "memUsedGb": round(mem_used / (1024 ** 3), 1),
        "memTotalGb": round(mem_total / (1024 ** 3), 1),
        "swapPct": round(swap_pct, 1),
        "swapUsedGb": round(swap_used / (1024 ** 3), 1),
        "swapTotalGb": round(swap_total / (1024 ** 3), 1),
        "diskPct": round(disk_pct, 1),
        "diskUsedGb": round(disk_used / (1024 ** 3), 1),
        "diskTotalGb": round(disk_total / (1024 ** 3), 1),
        "dlBps": round(dl_bps, 0),
        "ulBps": round(ul_bps, 0),
        "dlTotalBytes": int(rx_total),
        "ulTotalBytes": int(tx_total),
    }


def list_mpris_services():
    rc, out = run_cmd(["busctl", "--user", "--list"], timeout=1.5)
    services = []
    if rc == 0:
        for line in out.splitlines():
            name = line.split()[0] if line.strip() else ""
            if name.startswith("org.mpris.MediaPlayer2."):
                services.append(name)
    return services


def cmd_media():
    # Prefer playerctl when installed (richer metadata)
    if shutil.which("playerctl"):
        fmt = "{{status}}\t{{playerName}}\t{{title}}\t{{artist}}\t{{album}}\t{{mpris:artUrl}}"
        rc, out = run_cmd(["playerctl", "metadata", "--format", fmt], timeout=1.5)
        if rc == 0 and out:
            parts = out.split("\t")
            while len(parts) < 6:
                parts.append("")
            _, shuf = run_cmd(["playerctl", "shuffle"], timeout=1.0)
            _, loop = run_cmd(["playerctl", "loop"], timeout=1.0)
            return {
                "ok": True,
                "active": True,
                "status": parts[0] or "Stopped",
                "player": parts[1],
                "title": parts[2],
                "artist": parts[3],
                "album": parts[4],
                "artUrl": parts[5],
                "shuffle": shuf.strip().lower() == "on",
                "loop": loop.strip() or "None",
            }
        return {"ok": True, "active": False, "status": "Stopped", "title": "", "artist": "", "artUrl": ""}

    # Native KDE/systemd fallback via qdbus6 or busctl
    qdbus = find_dbus_tool()
    services = list_mpris_services()
    if not services or not qdbus:
        return {"ok": True, "active": False, "status": "Stopped", "title": "", "artist": "", "artUrl": ""}

    chosen = services[0]
    best_status = "Stopped"
    for svc in services:
        rc, st = run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.PlaybackStatus"], timeout=1.0)
        if rc == 0 and st.strip() == "Playing":
            chosen = svc
            best_status = "Playing"
            break
        if rc == 0 and st.strip():
            best_status = st.strip()
            chosen = svc

    rc, meta_raw = run_cmd([qdbus, chosen, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.Metadata"], timeout=1.5)
    title = artist = album = art = ""
    if rc == 0 and meta_raw:
        for line in meta_raw.splitlines():
            if line.startswith("xesam:title:"):
                title = line.split(":", 2)[2].strip()
            elif line.startswith("xesam:artist:"):
                artist = line.split(":", 2)[2].strip()
            elif line.startswith("xesam:album:"):
                album = line.split(":", 2)[2].strip()
            elif line.startswith("mpris:artUrl:"):
                art = line.split(":", 2)[2].strip()

    _, shuf_raw = run_cmd([qdbus, chosen, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.Shuffle"], timeout=1.0)
    _, loop_raw = run_cmd([qdbus, chosen, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.LoopStatus"], timeout=1.0)
    player_name = chosen.replace("org.mpris.MediaPlayer2.", "").split(".")[0].capitalize()
    return {
        "ok": True,
        "active": True,
        "status": best_status,
        "player": player_name,
        "title": title,
        "artist": artist,
        "album": album,
        "artUrl": art,
        "shuffle": shuf_raw.strip().lower() == "true",
        "loop": loop_raw.strip() or "None",
    }


def cmd_media_action(action):
    allowed = {"playpause", "next", "prev", "shuffle", "loop"}
    if action not in allowed:
        return {"ok": False, "error": "invalid action"}
    if shutil.which("playerctl"):
        if action == "playpause":
            run_cmd(["playerctl", "play-pause"], timeout=1.5)
        elif action == "next":
            run_cmd(["playerctl", "next"], timeout=1.5)
        elif action == "prev":
            run_cmd(["playerctl", "previous"], timeout=1.5)
        elif action == "shuffle":
            run_cmd(["playerctl", "shuffle", "Toggle"], timeout=1.5)
        elif action == "loop":
            _, cur = run_cmd(["playerctl", "loop"], timeout=1.0)
            nxt = "Playlist" if cur == "None" else ("Track" if cur == "Playlist" else "None")
            run_cmd(["playerctl", "loop", nxt], timeout=1.5)
        return cmd_media()

    qdbus = find_dbus_tool()
    services = list_mpris_services()
    if services and qdbus:
        svc = services[0]
        for s in services:
            rc, st = run_cmd([qdbus, s, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.PlaybackStatus"], timeout=1.0)
            if rc == 0 and st.strip() == "Playing":
                svc = s
                break
        if action == "playpause":
            run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.PlayPause"], timeout=1.5)
        elif action == "next":
            run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.Next"], timeout=1.5)
        elif action == "prev":
            run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.Previous"], timeout=1.5)
        elif action == "shuffle":
            _, cur = run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.Shuffle"], timeout=1.0)
            nxt = "false" if cur.strip().lower() == "true" else "true"
            run_cmd(["busctl", "--user", "set-property", svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Shuffle", "b", nxt], timeout=1.5)
        elif action == "loop":
            _, cur = run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.LoopStatus"], timeout=1.0)
            nxt = "Playlist" if cur == "None" else ("Track" if cur == "Playlist" else "None")
            run_cmd(["busctl", "--user", "set-property", svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "LoopStatus", "s", nxt], timeout=1.5)
    return cmd_media()


def parse_pactl_pct(vol_obj):
    if not isinstance(vol_obj, dict):
        return 0
    vals = []
    for ch in vol_obj.values():
        if isinstance(ch, dict):
            vp = str(ch.get("value_percent", "0%")).replace("%", "").strip()
            try:
                vals.append(int(vp))
            except Exception:
                pass
    return round(sum(vals) / len(vals)) if vals else 0


def friendly_audio_label(item, fallback_prefix):
    desc = item.get("description") or item.get("name") or fallback_prefix
    active_port = item.get("active_port") or ""
    ports = item.get("ports") or []
    port_desc = ""
    if active_port and isinstance(ports, list):
        for p in ports:
            if isinstance(p, dict) and p.get("name") == active_port:
                port_desc = str(p.get("description") or "")
                break
    if port_desc:
        short_desc = desc.replace("Analog Stereo", "").replace("Digital Stereo", "").strip()
        if port_desc.lower() not in short_desc.lower():
            return f"{port_desc} · {short_desc}" if short_desc else port_desc
    return desc


def cmd_audio():
    if shutil.which("pactl"):
        rc1, s_out = run_cmd(["pactl", "-f", "json", "list", "sinks"], timeout=2.0)
        rc2, src_out = run_cmd(["pactl", "-f", "json", "list", "sources"], timeout=2.0)
        rc3, app_out = run_cmd(["pactl", "-f", "json", "list", "sink-inputs"], timeout=2.0)
        _, def_sink = run_cmd(["pactl", "get-default-sink"], timeout=1.0)
        _, def_src = run_cmd(["pactl", "get-default-source"], timeout=1.0)
        sinks, sources, apps = [], [], []
        if rc1 == 0 and s_out:
            try:
                for item in json.loads(s_out):
                    name = item.get("name", "")
                    sinks.append({
                        "id": str(item.get("index", name)),
                        "name": name,
                        "label": friendly_audio_label(item, "Çıkış"),
                        "volume": parse_pactl_pct(item.get("volume")),
                        "muted": bool(item.get("mute", False)),
                        "isDefault": name == def_sink,
                    })
            except Exception:
                pass
        if rc2 == 0 and src_out:
            try:
                for item in json.loads(src_out):
                    name = item.get("name", "")
                    if name.endswith(".monitor"):
                        continue
                    sources.append({
                        "id": str(item.get("index", name)),
                        "name": name,
                        "label": friendly_audio_label(item, "Mikrofon"),
                        "volume": parse_pactl_pct(item.get("volume")),
                        "muted": bool(item.get("mute", False)),
                        "isDefault": name == def_src,
                    })
            except Exception:
                pass
        if rc3 == 0 and app_out:
            try:
                for item in json.loads(app_out):
                    props = item.get("properties") or {}
                    label = props.get("application.name") or props.get("media.name") or ("App #" + str(item.get("index", "")))
                    apps.append({
                        "id": str(item.get("index", "")),
                        "label": label,
                        "volume": parse_pactl_pct(item.get("volume")),
                        "muted": bool(item.get("mute", False)),
                    })
            except Exception:
                pass
        # Disambiguate if a sink and source still share identical text
        sink_labels = {s["label"] for s in sinks}
        for src in sources:
            if src["label"] in sink_labels:
                src["label"] = src["label"] + " (Mikrofon)"
        return {"ok": True, "backend": "pactl", "sinks": sinks, "sources": sources, "apps": apps}

    # Fallback: wpctl (WirePlumber)
    if shutil.which("wpctl"):
        sinks, sources = [], []
        rc, out = run_cmd(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"], timeout=1.0)
        if rc == 0 and out:
            m = re.search(r"([0-9.]+)", out)
            vol = round(float(m.group(1)) * 100) if m else 0
            sinks.append({"id": "@DEFAULT_AUDIO_SINK@", "label": "Varsayılan Çıkış", "volume": vol, "muted": "MUTED" in out, "isDefault": True})
        rc, out = run_cmd(["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"], timeout=1.0)
        if rc == 0 and out:
            m = re.search(r"([0-9.]+)", out)
            vol = round(float(m.group(1)) * 100) if m else 0
            sources.append({"id": "@DEFAULT_AUDIO_SOURCE@", "label": "Varsayılan Mikrofon", "volume": vol, "muted": "MUTED" in out, "isDefault": True})
        return {"ok": True, "backend": "wpctl", "sinks": sinks, "sources": sources, "apps": []}

    return {"ok": False, "error": "no audio backend", "sinks": [], "sources": [], "apps": []}


def cmd_audio_vol(kind, target_id, pct_str):
    try:
        pct = max(0, min(150, int(round(float(pct_str)))))
    except Exception:
        return {"ok": False, "error": "bad volume"}
    if not re.match(r"^[A-Za-z0-9_.@:-]+$", target_id):
        return {"ok": False, "error": "bad id"}
    if shutil.which("pactl"):
        if kind == "sink":
            run_cmd(["pactl", "set-sink-volume", target_id, f"{pct}%"], timeout=1.5)
        elif kind == "source":
            run_cmd(["pactl", "set-source-volume", target_id, f"{pct}%"], timeout=1.5)
        elif kind == "app":
            run_cmd(["pactl", "set-sink-input-volume", target_id, f"{pct}%"], timeout=1.5)
    elif shutil.which("wpctl"):
        run_cmd(["wpctl", "set-volume", target_id, f"{pct / 100.0:.2f}"], timeout=1.5)
    return cmd_audio()


def cmd_audio_mute(kind, target_id):
    if not re.match(r"^[A-Za-z0-9_.@:-]+$", target_id):
        return {"ok": False, "error": "bad id"}
    if shutil.which("pactl"):
        if kind == "sink":
            run_cmd(["pactl", "set-sink-mute", target_id, "toggle"], timeout=1.5)
        elif kind == "source":
            run_cmd(["pactl", "set-source-mute", target_id, "toggle"], timeout=1.5)
        elif kind == "app":
            run_cmd(["pactl", "set-sink-input-mute", target_id, "toggle"], timeout=1.5)
    elif shutil.which("wpctl"):
        run_cmd(["wpctl", "set-mute", target_id, "toggle"], timeout=1.5)
    return cmd_audio()


DDC_CACHE_FILE = "/tmp/odak-hud-ddc-cache.json"


def _busctl_get_prop(service, path, iface, prop):
    rc, out = run_cmd(["busctl", "--user", "--json=short", "get-property", service, path, iface, prop], timeout=1.0)
    if rc == 0 and out:
        try:
            obj = json.loads(out)
            if "data" in obj:
                return obj["data"]
        except Exception:
            pass
    rc, out = run_cmd(["busctl", "--user", "get-property", service, path, iface, prop], timeout=1.0)
    if rc == 0 and out:
        parts = out.split(None, 1)
        if len(parts) == 2:
            sig, val = parts[0], parts[1].strip()
            if sig == "b":
                return val.lower() == "true"
            if sig in ("i", "u", "n", "q", "x", "t"):
                try:
                    return int(val)
                except Exception:
                    return None
            if sig == "s":
                return val.strip('"')
            if sig == "as":
                return re.findall(r'"([^"]*)"', val)
    return None


def _screenbrightness_displays():
    """Plasma 6.2+ PowerDevil per-display D-Bus interface (all internal & DDC/CI monitors)."""
    qdbus = find_dbus_tool()
    names = []
    chosen_svc = "org.kde.ScreenBrightness"

    for svc in ("org.kde.ScreenBrightness", "org.kde.Solid.PowerManagement"):
        if shutil.which("busctl"):
            res = _busctl_get_prop(svc, "/org/kde/ScreenBrightness", "org.kde.ScreenBrightness", "DisplaysDBusNames")
            if isinstance(res, list) and res:
                names = res
                chosen_svc = svc
                break
        if qdbus:
            rc, out = run_cmd([qdbus, svc, "/org/kde/ScreenBrightness", "org.kde.ScreenBrightness.DisplaysDBusNames"], timeout=1.2)
            if rc == 0 and out:
                parsed = [ln.strip() for ln in out.splitlines() if ln.strip() and re.match(r"^[A-Za-z0-9_]+$", ln.strip())]
                if parsed:
                    names = parsed
                    chosen_svc = svc
                    break

    if not names:
        return []

    out = []
    for name in names:
        dname = str(name or "").strip()
        if not re.match(r"^[A-Za-z0-9_]+$", dname):
            continue
        path = f"/org/kde/ScreenBrightness/{dname}"
        iface = "org.kde.ScreenBrightness.Display"

        label = _busctl_get_prop(chosen_svc, path, iface, "Label") if shutil.which("busctl") else None
        cur = _busctl_get_prop(chosen_svc, path, iface, "Brightness") if shutil.which("busctl") else None
        mx = _busctl_get_prop(chosen_svc, path, iface, "MaxBrightness") if shutil.which("busctl") else None
        is_int = _busctl_get_prop(chosen_svc, path, iface, "IsInternal") if shutil.which("busctl") else None

        if (cur is None or mx is None) and qdbus:
            if label is None:
                _, lout = run_cmd([qdbus, chosen_svc, path, f"{iface}.Label"], timeout=1.0)
                label = lout or dname
            if cur is None:
                rc, cout = run_cmd([qdbus, chosen_svc, path, f"{iface}.Brightness"], timeout=1.0)
                if rc == 0:
                    try:
                        cur = int(cout)
                    except Exception:
                        pass
            if mx is None:
                rc, mout = run_cmd([qdbus, chosen_svc, path, f"{iface}.MaxBrightness"], timeout=1.0)
                if rc == 0:
                    try:
                        mx = int(mout)
                    except Exception:
                        pass
            if is_int is None:
                _, iout = run_cmd([qdbus, chosen_svc, path, f"{iface}.IsInternal"], timeout=1.0)
                is_int = iout.strip().lower() == "true"

        try:
            cur_i = int(cur)
            mx_i = int(mx)
        except Exception:
            continue
        if mx_i <= 0:
            continue
        out.append({
            "id": f"sb:{dname}",
            "label": str(label or dname),
            "percent": max(0, min(100, round(cur_i / mx_i * 100))),
            "kind": "screenbrightness",
            "maxRaw": mx_i,
            "isInternal": bool(is_int),
            "svc": chosen_svc,
        })
    return out


def _ddc_displays():
    """Fallback external DDC/CI display enumeration via ddcutil (cached 120s)."""
    if not shutil.which("ddcutil"):
        return []
    now = time.time()
    cached = None
    try:
        with open(DDC_CACHE_FILE, "r", encoding="utf-8") as f:
            obj = json.load(f)
            if now - obj.get("ts", 0) < 120 and isinstance(obj.get("buses"), list):
                cached = obj["buses"]
    except Exception:
        cached = None
    if cached is None:
        cached = []
        rc, out = run_cmd(["ddcutil", "detect", "--brief"], timeout=5.0)
        if rc == 0 and out:
            cur_bus = None
            cur_model = ""
            for line in out.splitlines():
                ls = line.strip()
                mb = re.search(r"/dev/i2c-(\d+)", ls)
                if mb:
                    cur_bus = mb.group(1)
                if ls.lower().startswith("monitor:") or ls.lower().startswith("model:"):
                    parts = ls.split(":", 1)[1].strip()
                    if parts:
                        # format often "MFG:Model:Serial" -> take non-empty parts
                        toks = [t.strip() for t in parts.split(":") if t.strip()]
                        cur_model = toks[1] if len(toks) >= 2 else (toks[0] if toks else parts)
                if ls == "" and cur_bus:
                    cached.append({"bus": cur_bus, "label": cur_model or f"Harici Ekran (i2c-{cur_bus})"})
                    cur_bus = None
                    cur_model = ""
            if cur_bus:
                cached.append({"bus": cur_bus, "label": cur_model or f"Harici Ekran (i2c-{cur_bus})"})
        try:
            with open(DDC_CACHE_FILE, "w", encoding="utf-8") as f:
                json.dump({"ts": now, "buses": cached}, f)
        except Exception:
            pass
    out_list = []
    for entry in cached:
        bus = str(entry.get("bus", ""))
        if not bus.isdigit():
            continue
        rc, vout = run_cmd(["ddcutil", "--bus", bus, "getvcp", "10", "--brief"], timeout=2.5)
        pct = 100
        if rc == 0 and vout:
            m = re.search(r"VCP\s+10\s+C\s+(\d+)\s+(\d+)", vout)
            if m:
                c, mx = int(m.group(1)), int(m.group(2))
                if mx > 0:
                    pct = max(0, min(100, round(c / mx * 100)))
        out_list.append({
            "id": f"ddc:{bus}",
            "label": str(entry.get("label") or f"Ekran {bus}"),
            "percent": pct,
            "kind": "ddc",
            "isInternal": False,
        })
    return out_list


def cmd_power(force_ddc=False, refresh_cache=False):
    if refresh_cache:
        try:
            os.remove(DDC_CACHE_FILE)
        except Exception:
            pass

    # 1. Preferred: Plasma 6.2+ PowerDevil per-display D-Bus (all monitors independently!)
    displays = _screenbrightness_displays()

    # 2. Add sysfs backlights if D-Bus returned nothing
    if not displays:
        for bdir in sorted(glob.glob("/sys/class/backlight/*")):
            bname = os.path.basename(bdir)
            cur = read_int(os.path.join(bdir, "brightness"))
            mx = read_int(os.path.join(bdir, "max_brightness"))
            if cur is not None and mx and mx > 0:
                displays.append({
                    "id": "bl:" + bname,
                    "label": "Yerleşik Ekran",
                    "percent": max(0, min(100, round(cur / mx * 100))),
                    "kind": "backlight",
                    "isInternal": True,
                })

    # 3. Run ddcutil external monitor scan if no external monitor yet or forced in settings
    has_external = any(not d.get("isInternal", False) for d in displays)
    if force_ddc or not has_external:
        existing_labels = {str(d.get("label", "")).lower() for d in displays}
        for dd in _ddc_displays():
            if dd["label"].lower() not in existing_labels:
                displays.append(dd)

    # 4. Last-resort fallback: legacy single PowerDevil BrightnessControl
    qdbus = find_dbus_tool()
    if not displays and qdbus:
        rc, out = run_cmd([qdbus, "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightness"], timeout=1.2)
        rc2, mout = run_cmd([qdbus, "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax"], timeout=1.2)
        if rc == 0 and rc2 == 0:
            try:
                cur, mx = int(out), int(mout)
                if mx > 0:
                    displays.append({
                        "id": "pd:0",
                        "label": "Ekran",
                        "percent": max(0, min(100, round(cur / mx * 100))),
                        "kind": "powerdevil",
                        "maxRaw": mx,
                        "isInternal": True,
                    })
            except Exception:
                pass

    # 5. Night Light (KWin)
    nl_running = False
    nl_inhibited = False
    nl_temp = 3500
    if shutil.which("busctl"):
        r = _busctl_get_prop("org.kde.KWin.NightLight", "/org/kde/KWin/NightLight", "org.kde.KWin.NightLight", "running")
        if r is not None:
            nl_running = bool(r)
        inh = _busctl_get_prop("org.kde.KWin.NightLight", "/org/kde/KWin/NightLight", "org.kde.KWin.NightLight", "inhibited")
        if inh is not None:
            nl_inhibited = bool(inh)
        tk = _busctl_get_prop("org.kde.KWin.NightLight", "/org/kde/KWin/NightLight", "org.kde.KWin.NightLight", "currentTemperature")
        if isinstance(tk, int) and tk > 0:
            nl_temp = tk

    # 6. Color scheme (dark/light)
    scheme = ""
    if shutil.which("kreadconfig6"):
        _, scheme = run_cmd(["kreadconfig6", "--group", "General", "--key", "ColorScheme"], timeout=1.0)
    is_dark = "light" not in scheme.lower()

    return {
        "ok": True,
        "displays": displays,
        "nightLight": {
            "running": nl_running,
            "inhibited": nl_inhibited,
            "tempK": nl_temp,
        },
        "colorScheme": scheme or ("BreezeDark" if is_dark else "BreezeLight"),
        "isDark": is_dark,
    }


def cmd_power_bright(disp_id, pct_str, osd_mode="0", force_ddc=False):
    try:
        pct = max(5, min(100, int(round(float(pct_str)))))
    except Exception:
        return {"ok": False, "error": "bad percent"}
    flag = "1" if str(osd_mode) == "1" else "0"
    qdbus = find_dbus_tool()
    if disp_id.startswith("sb:"):
        dname = disp_id[3:]
        if re.match(r"^[A-Za-z0-9_]+$", dname):
            path = f"/org/kde/ScreenBrightness/{dname}"
            iface = "org.kde.ScreenBrightness.Display"
            for svc in ("org.kde.ScreenBrightness", "org.kde.Solid.PowerManagement"):
                mx = _busctl_get_prop(svc, path, iface, "MaxBrightness") if shutil.which("busctl") else None
                if mx is None and qdbus:
                    rc, mout = run_cmd([qdbus, svc, path, f"{iface}.MaxBrightness"], timeout=1.0)
                    if rc == 0:
                        try:
                            mx = int(mout)
                        except Exception:
                            pass
                if isinstance(mx, int) and mx > 0:
                    raw = max(0, min(mx, round(mx * pct / 100)))
                    done = False
                    if qdbus:
                        rc, _ = run_cmd([qdbus, svc, path, f"{iface}.SetBrightness", str(raw), flag], timeout=1.5)
                        done = (rc == 0)
                    if not done and shutil.which("busctl"):
                        rc, _ = run_cmd(["busctl", "--user", "call", svc, path, iface, "SetBrightness", "iu", str(raw), flag], timeout=1.5)
                        if rc != 0:
                            rc, _ = run_cmd(["busctl", "--user", "call", svc, path, iface, "SetBrightness", "uu", str(raw), flag], timeout=1.5)
                    break
    elif disp_id.startswith("ddc:") and shutil.which("ddcutil"):
        bus = disp_id[4:]
        if bus.isdigit():
            run_cmd(["ddcutil", "--bus", bus, "setvcp", "10", str(pct)], timeout=3.0)
    elif disp_id.startswith("bl:") and shutil.which("brightnessctl"):
        dev = disp_id[3:]
        if re.match(r"^[A-Za-z0-9_.:-]+$", dev):
            run_cmd(["brightnessctl", "-d", dev, "set", f"{pct}%"], timeout=1.5)
    elif qdbus:
        rc, mout = run_cmd([qdbus, "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax"], timeout=1.2)
        if rc == 0:
            try:
                raw = max(1, round(int(mout) * pct / 100))
                run_cmd([qdbus, "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightness", str(raw)], timeout=1.5)
            except Exception:
                pass
    return cmd_power(force_ddc=force_ddc)


def cmd_power_night():
    if shutil.which("kwriteconfig6") and shutil.which("qdbus6"):
        rc, cur = run_cmd(["kreadconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active"], timeout=1.0)
        new_val = "false" if cur.strip().lower() == "true" else "true"
        run_cmd(["kwriteconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active", new_val], timeout=1.2)
        run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"], timeout=1.5)
    return cmd_power()


def cmd_power_theme(mode, dark_scheme="BreezeDark", light_scheme="BreezeLight"):
    if shutil.which("plasma-apply-colorscheme"):
        scheme = light_scheme if mode == "light" else dark_scheme
        if re.match(r"^[A-Za-z0-9_ .()-]+$", str(scheme or "")):
            run_cmd(["plasma-apply-colorscheme", str(scheme)], timeout=2.0)
    return cmd_power()


def cmd_kdeconnect():
    qdbus = find_dbus_tool()
    devices = []
    if qdbus:
        rc, out = run_cmd([qdbus, "org.kde.kdeconnect", "/modules/kdeconnect", "org.kde.kdeconnect.daemon.devices", "true", "true"], timeout=1.5)
        if rc == 0 and out:
            for dev_id in [l.strip() for l in out.splitlines() if l.strip()]:
                if not re.match(r"^[A-Za-z0-9_-]+$", dev_id):
                    continue
                _, dname = run_cmd([qdbus, "org.kde.kdeconnect", f"/modules/kdeconnect/devices/{dev_id}", "org.kde.kdeconnect.device.name"], timeout=1.0)
                _, charge = run_cmd([qdbus, "org.kde.kdeconnect", f"/modules/kdeconnect/devices/{dev_id}/battery", "org.kde.kdeconnect.device.battery.charge"], timeout=1.0)
                _, is_chg = run_cmd([qdbus, "org.kde.kdeconnect", f"/modules/kdeconnect/devices/{dev_id}/battery", "org.kde.kdeconnect.device.battery.isCharging"], timeout=1.0)
                bat = -1
                try:
                    bat = int(charge)
                except Exception:
                    pass
                devices.append({
                    "id": dev_id,
                    "name": dname or dev_id,
                    "battery": bat,
                    "charging": is_chg.strip().lower() == "true",
                })
    return {"ok": True, "devices": devices}


def cmd_kdeconnect_ring(dev_id):
    qdbus = find_dbus_tool()
    if qdbus and re.match(r"^[A-Za-z0-9_-]+$", dev_id):
        run_cmd([qdbus, "org.kde.kdeconnect", f"/modules/kdeconnect/devices/{dev_id}/findmyphone", "org.kde.kdeconnect.device.findmyphone.ring"], timeout=1.5)
    return {"ok": True}


def cmd_launch(key):
    mapping = {
        "sysmon": ["plasma-systemmonitor"],
        "audio": ["systemsettings", "kcm_pulseaudio"],
        "night": ["systemsettings", "kcm_nightlight"],
        "theme": ["systemsettings", "kcm_lookandfeel"],
        "kdeconnect": ["kdeconnect-app"],
    }
    args = mapping.get(key)
    if not args:
        return {"ok": False, "error": "unknown launch target"}
    if not shutil.which(args[0]):
        return {"ok": False, "error": f"{args[0]} not found"}
    try:
        subprocess.Popen(
            args,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return {"ok": True}
    except Exception as e:
        return {"ok": False, "error": str(e)}


def main():
    argv = sys.argv[1:]
    if not argv:
        print(json.dumps({"ok": False, "error": "missing command"}))
        return
    c = argv[0]
    if c == "stats":
        out = cmd_stats()
    elif c == "media":
        out = cmd_media()
    elif c == "media-cmd" and len(argv) >= 2:
        out = cmd_media_action(argv[1])
    elif c == "audio":
        out = cmd_audio()
    elif c == "audio-vol" and len(argv) >= 4:
        out = cmd_audio_vol(argv[1], argv[2], argv[3])
    elif c == "audio-mute" and len(argv) >= 3:
        out = cmd_audio_mute(argv[1], argv[2])
    elif c == "power":
        force = "ddc" in argv[1:]
        refresh = "refresh" in argv[1:]
        out = cmd_power(force_ddc=force, refresh_cache=refresh)
    elif c == "power-bright" and len(argv) >= 3:
        osd_m = argv[3] if len(argv) >= 4 else "0"
        f_ddc = len(argv) >= 5 and argv[4] == "ddc"
        out = cmd_power_bright(argv[1], argv[2], osd_mode=osd_m, force_ddc=f_ddc)
    elif c == "power-night":
        out = cmd_power_night()
    elif c == "power-theme" and len(argv) >= 2:
        d_sc = argv[2] if len(argv) >= 3 else "BreezeDark"
        l_sc = argv[3] if len(argv) >= 4 else "BreezeLight"
        out = cmd_power_theme(argv[1], dark_scheme=d_sc, light_scheme=l_sc)
    elif c == "kdeconnect":
        out = cmd_kdeconnect()
    elif c == "kdeconnect-ring" and len(argv) >= 2:
        out = cmd_kdeconnect_ring(argv[1])
    elif c == "launch" and len(argv) >= 2:
        out = cmd_launch(argv[1])
    else:
        out = {"ok": False, "error": "unknown command"}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
