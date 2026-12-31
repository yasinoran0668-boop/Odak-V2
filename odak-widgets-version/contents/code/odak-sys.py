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
  qalc-info                     -> Check libqalculate (qalc) availability/version
  qalc <expr> [angle] [appr] [frac] -> Evaluate via libqalculate (with TR aliases)
  qalc-rates                    -> Update exchange rates via qalc -e
  launch <key>                  -> Launch whitelisted KDE tool
"""

import base64
import glob
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request

PREV_FILE = "/tmp/odak-hud-sys-prev.json"
ART_CACHE_DIR = "/tmp/odak-hud-art"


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


def _unwrap_busctl_val(val):
    if isinstance(val, dict) and "type" in val and "data" in val:
        return _unwrap_busctl_val(val["data"])
    if isinstance(val, list):
        return [_unwrap_busctl_val(x) for x in val]
    if isinstance(val, dict):
        return {k: _unwrap_busctl_val(v) for k, v in val.items()}
    return val


def list_mpris_services():
    services = []
    seen = set()
    rc, out = run_cmd(["busctl", "--user", "--list"], timeout=1.5)
    if rc == 0 and out:
        for line in out.splitlines():
            name = line.split()[0] if line.strip() else ""
            if not name.startswith("org.mpris.MediaPlayer2."):
                continue
            # Skip playerctld meta-proxy to avoid duplicating the last-clicked player
            if name == "org.mpris.MediaPlayer2.playerctld":
                continue
            if name not in seen:
                seen.add(name)
                services.append(name)
    services.sort()
    return services


def _extract_yt_id(url_str):
    if not url_str:
        return ""
    u = str(url_str)
    patterns = [
        r"(?:youtube\.com/watch\?.*?v=|youtu\.be/|youtube\.com/shorts/|youtube\.com/embed/)([A-Za-z0-9_-]{11})",
    ]
    for pat in patterns:
        m = re.search(pat, u)
        if m:
            return m.group(1)
    return ""


def _cleanup_art_cache():
    try:
        if not os.path.isdir(ART_CACHE_DIR):
            return
        now = time.time()
        for fn in os.listdir(ART_CACHE_DIR):
            fp = os.path.join(ART_CACHE_DIR, fn)
            try:
                if now - os.path.getmtime(fp) > 7200:
                    os.remove(fp)
            except Exception:
                pass
    except Exception:
        pass


def _resolve_art_url(raw_art, media_url=""):
    art = str(raw_art or "").strip()
    yt_id = _extract_yt_id(media_url)
    if not art and yt_id:
        art = f"https://i.ytimg.com/vi/{yt_id}/hqdefault.jpg"
    if not art:
        return ""

    # Already a local file URL
    if art.startswith("file://"):
        local_path = urllib.parse.unquote(art[7:])
        if os.path.isfile(local_path) and os.path.getsize(local_path) > 0:
            return art
        if yt_id:
            art = f"https://i.ytimg.com/vi/{yt_id}/hqdefault.jpg"
        else:
            return ""

    # Data URI (Chromium/Firefox sometimes sends huge inline base64 images)
    if art.startswith("data:image/"):
        try:
            header, b64data = art.split(",", 1)
            if ";base64" not in header:
                return art
            ext = ".png" if "png" in header else (".webp" if "webp" in header else ".jpg")
            os.makedirs(ART_CACHE_DIR, exist_ok=True)
            digest = hashlib.sha1(art[:256].encode("utf-8", errors="ignore")).hexdigest()[:16]
            dest = os.path.join(ART_CACHE_DIR, f"data_{digest}{ext}")
            if not (os.path.isfile(dest) and os.path.getsize(dest) > 0):
                raw = base64.b64decode(b64data, validate=False)
                if 0 < len(raw) <= 3 * 1024 * 1024:
                    with open(dest, "wb") as f:
                        f.write(raw)
                else:
                    return ""
            return "file://" + urllib.parse.quote(dest)
        except Exception:
            return ""

    # Remote HTTP/HTTPS art (cache locally so Qt Quick never fails TLS/CORS/referrer)
    if art.startswith("https://") or art.startswith("http://"):
        try:
            os.makedirs(ART_CACHE_DIR, exist_ok=True)
            digest = hashlib.sha1(art.encode("utf-8", errors="ignore")).hexdigest()[:16]
            base_path = os.path.join(ART_CACHE_DIR, f"net_{digest}")
            fail_marker = base_path + ".fail"
            for ext in (".jpg", ".png", ".webp"):
                cand = base_path + ext
                if os.path.isfile(cand) and os.path.getsize(cand) > 0:
                    if time.time() - os.path.getmtime(cand) < 3600:
                        return "file://" + urllib.parse.quote(cand)
            if os.path.isfile(fail_marker) and time.time() - os.path.getmtime(fail_marker) < 30:
                return art
            req = urllib.request.Request(
                art,
                headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) OdakHUD/2.5"},
            )
            with urllib.request.urlopen(req, timeout=2.2) as resp:
                ctype = str(resp.headers.get("Content-Type", "")).lower()
                if "image/" not in ctype and not any(art.lower().split("?")[0].endswith(e) for e in (".jpg", ".jpeg", ".png", ".webp")):
                    raise ValueError("not an image")
                data = resp.read(3 * 1024 * 1024 + 1)
                if not data or len(data) > 3 * 1024 * 1024:
                    raise ValueError("bad size")
                ext = ".png" if "png" in ctype else (".webp" if "webp" in ctype else ".jpg")
                dest = base_path + ext
                with open(dest, "wb") as f:
                    f.write(data)
                if os.path.isfile(fail_marker):
                    try:
                        os.remove(fail_marker)
                    except Exception:
                        pass
                _cleanup_art_cache()
                return "file://" + urllib.parse.quote(dest)
        except Exception:
            try:
                with open(os.path.join(ART_CACHE_DIR, f"net_{hashlib.sha1(art.encode('utf-8', errors='ignore')).hexdigest()[:16]}.fail"), "w", encoding="utf-8") as f:
                    f.write("1")
            except Exception:
                pass
            return art

    return ""


def _friendly_mpris_name(svc, identity=""):
    ident = str(identity or "").strip()
    if ident:
        return ident
    short = svc.replace("org.mpris.MediaPlayer2.", "")
    short = short.split(".instance")[0].split(".")[0]
    mapping = {
        "chromium": "Chromium",
        "brave": "Brave",
        "firefox": "Firefox",
        "chrome": "Chrome",
        "vlc": "VLC",
        "spotify": "Spotify",
        "mpv": "MPV",
        "plasma-browser-integration": "Tarayıcı",
    }
    return mapping.get(short.lower(), short.capitalize() if short else "Medya")


def _valid_mpris_service(svc):
    return bool(svc) and bool(re.match(r"^org\.mpris\.MediaPlayer2\.[A-Za-z0-9_.-]+$", str(svc)))


def _read_mpris_player(svc, qdbus="", fetch_art=True):
    root_iface = "org.mpris.MediaPlayer2"
    player_iface = "org.mpris.MediaPlayer2.Player"
    path = "/org/mpris/MediaPlayer2"

    use_busctl = bool(shutil.which("busctl"))
    status = "Stopped"
    meta = {}
    identity = ""
    shuf = False
    loop = "None"
    can_next = False
    can_prev = False
    can_play = True
    can_pause = True
    can_seek = False
    pos_us = 0

    if use_busctl:
        st_raw = _busctl_get_prop(svc, path, player_iface, "PlaybackStatus")
        if st_raw is None:
            return None
        status = str(st_raw or "Stopped")
        m_raw = _busctl_get_prop(svc, path, player_iface, "Metadata")
        if isinstance(m_raw, dict):
            meta = _unwrap_busctl_val(m_raw)
        id_raw = _busctl_get_prop(svc, path, root_iface, "Identity")
        if isinstance(id_raw, str):
            identity = id_raw
        sh_raw = _busctl_get_prop(svc, path, player_iface, "Shuffle")
        if isinstance(sh_raw, bool):
            shuf = sh_raw
        lp_raw = _busctl_get_prop(svc, path, player_iface, "LoopStatus")
        if isinstance(lp_raw, str) and lp_raw:
            loop = lp_raw
        cn = _busctl_get_prop(svc, path, player_iface, "CanGoNext")
        if isinstance(cn, bool):
            can_next = cn
        cp = _busctl_get_prop(svc, path, player_iface, "CanGoPrevious")
        if isinstance(cp, bool):
            can_prev = cp
        cpl = _busctl_get_prop(svc, path, player_iface, "CanPlay")
        if isinstance(cpl, bool):
            can_play = cpl
        cpa = _busctl_get_prop(svc, path, player_iface, "CanPause")
        if isinstance(cpa, bool):
            can_pause = cpa
        cs = _busctl_get_prop(svc, path, player_iface, "CanSeek")
        if isinstance(cs, bool):
            can_seek = cs
        pr = _busctl_get_prop(svc, path, player_iface, "Position")
        if isinstance(pr, (int, float)):
            pos_us = max(0, int(pr))
    elif qdbus:
        rc, st = run_cmd([qdbus, svc, path, f"{player_iface}.PlaybackStatus"], timeout=1.0)
        if rc != 0 or not st.strip():
            return None
        status = st.strip()
        _, ident_out = run_cmd([qdbus, svc, path, f"{root_iface}.Identity"], timeout=0.8)
        identity = ident_out.strip()
        rc, meta_raw = run_cmd([qdbus, svc, path, f"{player_iface}.Metadata"], timeout=1.5)
        if rc == 0 and meta_raw:
            for line in meta_raw.splitlines():
                if ": " in line:
                    k, v = line.split(": ", 1)
                    meta[k.strip()] = v.strip()
        _, shuf_raw = run_cmd([qdbus, svc, path, f"{player_iface}.Shuffle"], timeout=0.8)
        shuf = shuf_raw.strip().lower() == "true"
        _, loop_raw = run_cmd([qdbus, svc, path, f"{player_iface}.LoopStatus"], timeout=0.8)
        loop = loop_raw.strip() or "None"
        _, cn_raw = run_cmd([qdbus, svc, path, f"{player_iface}.CanGoNext"], timeout=0.8)
        can_next = cn_raw.strip().lower() == "true"
        _, cp_raw = run_cmd([qdbus, svc, path, f"{player_iface}.CanGoPrevious"], timeout=0.8)
        can_prev = cp_raw.strip().lower() == "true"
        _, cs_raw = run_cmd([qdbus, svc, path, f"{player_iface}.CanSeek"], timeout=0.8)
        can_seek = cs_raw.strip().lower() == "true"
        _, p_raw = run_cmd([qdbus, svc, path, f"{player_iface}.Position"], timeout=0.8)
        try:
            pos_us = max(0, int(p_raw.strip()))
        except Exception:
            pos_us = 0
    else:
        return None

    title = str(meta.get("xesam:title") or "").strip()
    artist_val = meta.get("xesam:artist")
    if isinstance(artist_val, list):
        artist = ", ".join(str(a).strip() for a in artist_val if str(a).strip())
    else:
        artist = str(artist_val or "").strip()
    album = str(meta.get("xesam:album") or "").strip()
    media_url = str(meta.get("xesam:url") or "").strip()
    raw_art = str(meta.get("mpris:artUrl") or "").strip()
    track_id = str(meta.get("mpris:trackid") or "").strip()

    length_us = 0
    len_raw = meta.get("mpris:length")
    if isinstance(len_raw, (int, float)):
        length_us = max(0, int(len_raw))
    elif isinstance(len_raw, str):
        try:
            length_us = max(0, int(float(len_raw)))
        except Exception:
            length_us = 0

    art_url = _resolve_art_url(raw_art, media_url) if fetch_art else raw_art
    return {
        "id": svc,
        "player": _friendly_mpris_name(svc, identity),
        "status": status,
        "title": title,
        "artist": artist,
        "album": album,
        "artUrl": art_url,
        "shuffle": bool(shuf),
        "loop": loop or "None",
        "canGoNext": bool(can_next),
        "canGoPrevious": bool(can_prev),
        "canPlay": bool(can_play),
        "canPause": bool(can_pause),
        "canSeek": bool(can_seek),
        "positionSec": round(pos_us / 1_000_000.0, 1),
        "lengthSec": round(length_us / 1_000_000.0, 1),
        "trackId": track_id,
    }


def _playerctl_fallback():
    if not shutil.which("playerctl"):
        return []
    rc, plist = run_cmd(["playerctl", "-l"], timeout=1.2)
    if rc != 0 or not plist:
        return []
    out = []
    for pname in [ln.strip() for ln in plist.splitlines() if ln.strip()]:
        if pname == "playerctld":
            continue
        fmt = "{{status}}\t{{playerName}}\t{{title}}\t{{artist}}\t{{album}}\t{{mpris:artUrl}}\t{{xesam:url}}\t{{mpris:length}}\t{{position}}"
        rc2, meta_out = run_cmd(["playerctl", "-p", pname, "metadata", "--format", fmt], timeout=1.5)
        if rc2 != 0 or not meta_out:
            continue
        parts = meta_out.splitlines()[0].split("\t")
        while len(parts) < 9:
            parts.append("")
        _, shuf = run_cmd(["playerctl", "-p", pname, "shuffle"], timeout=0.8)
        _, loop = run_cmd(["playerctl", "-p", pname, "loop"], timeout=0.8)
        try:
            len_s = round(int(float(parts[7])) / 1_000_000.0, 1) if parts[7] else 0.0
        except Exception:
            len_s = 0.0
        try:
            pos_s = round(int(float(parts[8])) / 1_000_000.0, 1) if parts[8] else 0.0
        except Exception:
            pos_s = 0.0
        out.append({
            "id": f"pctl:{pname}",
            "player": parts[1].capitalize() if parts[1] else pname.capitalize(),
            "status": parts[0] or "Stopped",
            "title": parts[2],
            "artist": parts[3],
            "album": parts[4],
            "artUrl": _resolve_art_url(parts[5], parts[6]),
            "shuffle": shuf.strip().lower() == "on",
            "loop": loop.strip() or "None",
            "canGoNext": True,
            "canGoPrevious": True,
            "canPlay": True,
            "canPause": True,
            "canSeek": len_s > 0,
            "positionSec": pos_s,
            "lengthSec": len_s,
            "trackId": "",
        })
    return out


def cmd_media(selected_id=""):
    qdbus = find_dbus_tool()
    services = list_mpris_services()
    players = []
    for svc in services:
        # Read lightweight properties first; fetch/cache art only for selected/active player to stay fast
        info = _read_mpris_player(svc, qdbus=qdbus, fetch_art=False)
        if info is not None:
            players.append(info)

    if not players:
        players = _playerctl_fallback()

    if not players:
        return {
            "ok": True,
            "active": False,
            "selectedId": "",
            "players": [],
            "status": "Stopped",
            "player": "",
            "title": "",
            "artist": "",
            "album": "",
            "artUrl": "",
            "shuffle": False,
            "loop": "None",
            "canGoNext": False,
            "canGoPrevious": False,
            "canSeek": False,
            "positionSec": 0,
            "lengthSec": 0,
        }

    chosen = None
    if selected_id:
        for p in players:
            if p["id"] == selected_id:
                chosen = p
                break
    if chosen is None:
        for p in players:
            if p["status"] == "Playing":
                chosen = p
                break
    if chosen is None:
        for p in players:
            if p["status"] == "Paused":
                chosen = p
                break
    if chosen is None:
        chosen = players[0]

    # Resolve & cache cover art / YouTube thumbnail for the chosen player
    if not str(chosen["id"]).startswith("pctl:"):
        refreshed = _read_mpris_player(chosen["id"], qdbus=qdbus, fetch_art=True)
        if refreshed is not None:
            chosen = refreshed
            for i, p in enumerate(players):
                if p["id"] == chosen["id"]:
                    players[i] = chosen
                    break

    compact_players = [
        {
            "id": p["id"],
            "player": p["player"],
            "status": p["status"],
            "title": p["title"],
        }
        for p in players
    ]

    return {
        "ok": True,
        "active": bool(chosen.get("title") or chosen.get("artist") or chosen.get("status") != "Stopped"),
        "selectedId": chosen["id"],
        "players": compact_players,
        "status": chosen["status"],
        "player": chosen["player"],
        "title": chosen["title"],
        "artist": chosen["artist"],
        "album": chosen["album"],
        "artUrl": chosen["artUrl"],
        "shuffle": chosen["shuffle"],
        "loop": chosen["loop"],
        "canGoNext": chosen["canGoNext"],
        "canGoPrevious": chosen["canGoPrevious"],
        "canSeek": chosen["canSeek"],
        "positionSec": chosen["positionSec"],
        "lengthSec": chosen["lengthSec"],
    }


def _resolve_target_player(player_id=""):
    services = list_mpris_services()
    if player_id:
        if player_id.startswith("pctl:"):
            return player_id
        if player_id in services:
            return player_id
    qdbus = find_dbus_tool()
    if services:
        for svc in services:
            if shutil.which("busctl"):
                st = _busctl_get_prop(svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "PlaybackStatus")
                if st == "Playing":
                    return svc
            elif qdbus:
                rc, st = run_cmd([qdbus, svc, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player.PlaybackStatus"], timeout=0.8)
                if rc == 0 and st.strip() == "Playing":
                    return svc
        return services[0]
    if shutil.which("playerctl"):
        rc, plist = run_cmd(["playerctl", "-l"], timeout=1.0)
        if rc == 0 and plist:
            for ln in plist.splitlines():
                p = ln.strip()
                if p and p != "playerctld":
                    return f"pctl:{p}"
    return ""


def cmd_media_action(action, player_id=""):
    allowed = {"playpause", "play", "pause", "next", "prev", "shuffle", "loop", "seek-back", "seek-fwd", "raise"}
    if action not in allowed:
        return {"ok": False, "error": "invalid action"}
    svc = _resolve_target_player(player_id)
    if not svc:
        return cmd_media("")

    if svc.startswith("pctl:") and shutil.which("playerctl"):
        pname = svc[5:]
        if re.match(r"^[A-Za-z0-9_.-]+$", pname):
            if action == "playpause":
                run_cmd(["playerctl", "-p", pname, "play-pause"], timeout=1.5)
            elif action == "play":
                run_cmd(["playerctl", "-p", pname, "play"], timeout=1.5)
            elif action == "pause":
                run_cmd(["playerctl", "-p", pname, "pause"], timeout=1.5)
            elif action == "next":
                run_cmd(["playerctl", "-p", pname, "next"], timeout=1.5)
            elif action == "prev":
                run_cmd(["playerctl", "-p", pname, "previous"], timeout=1.5)
            elif action == "shuffle":
                run_cmd(["playerctl", "-p", pname, "shuffle", "Toggle"], timeout=1.5)
            elif action == "loop":
                _, cur = run_cmd(["playerctl", "-p", pname, "loop"], timeout=1.0)
                nxt = "Playlist" if cur == "None" else ("Track" if cur == "Playlist" else "None")
                run_cmd(["playerctl", "-p", pname, "loop", nxt], timeout=1.5)
            elif action == "seek-back":
                run_cmd(["playerctl", "-p", pname, "position", "10-"], timeout=1.5)
            elif action == "seek-fwd":
                run_cmd(["playerctl", "-p", pname, "position", "10+"], timeout=1.5)
        time.sleep(0.08)
        return cmd_media(selected_id=svc)

    if not _valid_mpris_service(svc):
        return cmd_media("")

    path = "/org/mpris/MediaPlayer2"
    root_iface = "org.mpris.MediaPlayer2"
    player_iface = "org.mpris.MediaPlayer2.Player"
    qdbus = find_dbus_tool()
    has_busctl = bool(shutil.which("busctl"))

    def _call_player(method, sig=None, *args):
        if has_busctl:
            cmd = ["busctl", "--user", "call", svc, path, player_iface, method]
            if sig:
                cmd.append(sig)
                cmd.extend(str(a) for a in args)
            rc, _ = run_cmd(cmd, timeout=1.5)
            if rc == 0:
                return True
        if qdbus:
            cmd = [qdbus, svc, path, f"{player_iface}.{method}"] + [str(a) for a in args]
            rc, _ = run_cmd(cmd, timeout=1.5)
            return rc == 0
        return False

    if action == "playpause":
        _call_player("PlayPause")
    elif action == "play":
        _call_player("Play")
    elif action == "pause":
        _call_player("Pause")
    elif action == "next":
        _call_player("Next")
    elif action == "prev":
        _call_player("Previous")
    elif action == "seek-back":
        _call_player("Seek", "x", "-10000000")
    elif action == "seek-fwd":
        _call_player("Seek", "x", "10000000")
    elif action == "shuffle" and has_busctl:
        cur = _busctl_get_prop(svc, path, player_iface, "Shuffle")
        nxt = "false" if bool(cur) else "true"
        run_cmd(["busctl", "--user", "set-property", svc, path, player_iface, "Shuffle", "b", nxt], timeout=1.5)
    elif action == "loop" and has_busctl:
        cur = str(_busctl_get_prop(svc, path, player_iface, "LoopStatus") or "None")
        nxt = "Playlist" if cur == "None" else ("Track" if cur == "Playlist" else "None")
        run_cmd(["busctl", "--user", "set-property", svc, path, player_iface, "LoopStatus", "s", nxt], timeout=1.5)
    elif action == "raise":
        if has_busctl:
            run_cmd(["busctl", "--user", "call", svc, path, root_iface, "Raise"], timeout=1.5)
        elif qdbus:
            run_cmd([qdbus, svc, path, f"{root_iface}.Raise"], timeout=1.5)

    time.sleep(0.08)
    return cmd_media(selected_id=svc)


def cmd_media_pos(player_id, sec_str):
    try:
        target_sec = max(0.0, float(sec_str))
    except Exception:
        return cmd_media(selected_id=player_id)
    svc = _resolve_target_player(player_id)
    if not svc:
        return cmd_media("")
    if svc.startswith("pctl:") and shutil.which("playerctl"):
        pname = svc[5:]
        if re.match(r"^[A-Za-z0-9_.-]+$", pname):
            run_cmd(["playerctl", "-p", pname, "position", f"{target_sec:.1f}"], timeout=1.5)
        time.sleep(0.08)
        return cmd_media(selected_id=svc)
    if not _valid_mpris_service(svc):
        return cmd_media("")
    path = "/org/mpris/MediaPlayer2"
    player_iface = "org.mpris.MediaPlayer2.Player"
    target_us = int(round(target_sec * 1_000_000))
    info = _read_mpris_player(svc, qdbus=find_dbus_tool(), fetch_art=False)
    if info and shutil.which("busctl"):
        tid = str(info.get("trackId") or "")
        done = False
        if tid and tid.startswith("/"):
            rc, _ = run_cmd(["busctl", "--user", "call", svc, path, player_iface, "SetPosition", "ox", tid, str(target_us)], timeout=1.5)
            done = (rc == 0)
        if not done:
            cur_us = int(round(float(info.get("positionSec", 0)) * 1_000_000))
            delta = target_us - cur_us
            run_cmd(["busctl", "--user", "call", svc, path, player_iface, "Seek", "x", str(delta)], timeout=1.5)
    time.sleep(0.08)
    return cmd_media(selected_id=svc)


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
    seen_names = set()
    for name in names:
        dname = str(name or "").strip()
        if not re.match(r"^[A-Za-z0-9_]+$", dname) or dname in seen_names:
            continue
        seen_names.add(dname)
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


INTERNAL_PANEL_TOKENS = ("boe", "auo", "lgd", "cmn", "ivo", "sdc", "edp", "built-in")


def _ddc_displays(allow_probe=False):
    """Opt-in fallback external DDC/CI display enumeration via ddcutil (heavily cached to prevent monitor blinking)."""
    if not shutil.which("ddcutil"):
        return []
    now = time.time()
    cache = {}
    try:
        with open(DDC_CACHE_FILE, "r", encoding="utf-8") as f:
            obj = json.load(f)
            if isinstance(obj, dict):
                cache = obj
    except Exception:
        cache = {}

    cached = cache.get("buses") if isinstance(cache.get("buses"), list) and (now - cache.get("ts", 0) < 300) else None
    if cached is None:
        if not allow_probe and isinstance(cache.get("buses"), list):
            cached = cache["buses"]
        else:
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
                            toks = [t.strip() for t in parts.split(":") if t.strip()]
                            cur_model = toks[1] if len(toks) >= 2 else (toks[0] if toks else parts)
                    if ls == "" and cur_bus:
                        cached.append({"bus": cur_bus, "label": cur_model or f"Harici Ekran (i2c-{cur_bus})", "pct": 100, "vcpTs": 0})
                        cur_bus = None
                        cur_model = ""
                if cur_bus:
                    cached.append({"bus": cur_bus, "label": cur_model or f"Harici Ekran (i2c-{cur_bus})", "pct": 100, "vcpTs": 0})
            cache = {"ts": now, "buses": cached}
            try:
                with open(DDC_CACHE_FILE, "w", encoding="utf-8") as f:
                    json.dump(cache, f)
            except Exception:
                pass

    dirty = False
    out_list = []
    for entry in cached:
        bus = str(entry.get("bus", ""))
        if not bus.isdigit():
            continue
        pct = int(entry.get("pct", 100)) if isinstance(entry.get("pct"), (int, float)) else 100
        vcp_ts = float(entry.get("vcpTs", 0) or 0)
        # Never poll DDC/CI getvcp every few seconds — I2C polling causes monitor blanking/flicker!
        if allow_probe or (now - vcp_ts >= 60):
            rc, vout = run_cmd(["ddcutil", "--bus", bus, "getvcp", "10", "--brief"], timeout=2.5)
            if rc == 0 and vout:
                m = re.search(r"VCP\s+10\s+C\s+(\d+)\s+(\d+)", vout)
                if m:
                    c, mx = int(m.group(1)), int(m.group(2))
                    if mx > 0:
                        pct = max(0, min(100, round(c / mx * 100)))
            entry["pct"] = pct
            entry["vcpTs"] = now
            dirty = True
        out_list.append({
            "id": f"ddc:{bus}",
            "label": str(entry.get("label") or f"Ekran {bus}"),
            "percent": pct,
            "kind": "ddc",
            "isInternal": False,
        })
    if dirty:
        try:
            with open(DDC_CACHE_FILE, "w", encoding="utf-8") as f:
                json.dump({"ts": cache.get("ts", now), "buses": cached}, f)
        except Exception:
            pass
    return out_list


def cmd_power(force_ddc=False, refresh_cache=False):
    if refresh_cache:
        try:
            os.remove(DDC_CACHE_FILE)
        except Exception:
            pass

    # 1. Preferred: Plasma 6.2+ PowerDevil per-display D-Bus (all monitors independently, zero I2C contention!)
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

    # 3. Strictly opt-in ddcutil fallback ONLY when PowerDevil exposes no external monitors
    #    (Running ddcutil alongside PowerDevil causes duplicate monitors like BOE/serial AND monitor flickering!)
    has_internal = any(bool(d.get("isInternal", False)) for d in displays)
    has_external = any(not bool(d.get("isInternal", False)) for d in displays)
    if force_ddc and not has_external:
        existing_labels = [str(d.get("label", "")).strip().lower() for d in displays]
        for dd in _ddc_displays(allow_probe=refresh_cache):
            lbl_low = dd["label"].strip().lower()
            if has_internal and any(tok in lbl_low for tok in INTERNAL_PANEL_TOKENS):
                continue
            if any(lbl_low == ex or (len(lbl_low) >= 4 and (lbl_low in ex or ex in lbl_low)) for ex in existing_labels):
                continue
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
            rc, _ = run_cmd(["ddcutil", "--bus", bus, "setvcp", "10", str(pct)], timeout=3.0)
            if rc == 0:
                try:
                    with open(DDC_CACHE_FILE, "r", encoding="utf-8") as f:
                        cache = json.load(f)
                    if isinstance(cache, dict) and isinstance(cache.get("buses"), list):
                        for entry in cache["buses"]:
                            if str(entry.get("bus", "")) == bus:
                                entry["pct"] = pct
                                entry["vcpTs"] = time.time()
                        with open(DDC_CACHE_FILE, "w", encoding="utf-8") as f:
                            json.dump(cache, f)
                except Exception:
                    pass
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


def _strip_ansi(s):
    return re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", str(s or ""))


def _normalize_tr_qalc_expr(raw):
    s = str(raw or "").strip()
    if not s:
        return ""
    s = (
        s.replace("×", "*")
        .replace("÷", "/")
        .replace("−", "-")
        .replace("–", "-")
        .replace("π", "pi")
        .replace("√", "sqrt")
        .replace("²", "^2")
        .replace("³", "^3")
        .replace("→", " to ")
        .replace("->", " to ")
    )
    # Temperature symbols before bare degree sign
    s = re.sub(r"°\s*C\b", " degC", s, flags=re.IGNORECASE)
    s = re.sub(r"°\s*F\b", " degF", s, flags=re.IGNORECASE)
    s = re.sub(r"°", " deg", s)

    # Turkish decimal commas (3,14 -> 3.14), then remaining commas -> semicolons for qalc args
    s = re.sub(r"(\d),(\d)", r"\1.\2", s)
    s = s.replace(",", ";")

    # Turkish math/CAS function names (word boundary safe, case-insensitive)
    fn_map = [
        (r"\btürev\b|\bturev\b", "diff"),
        (r"\bintegral\b", "integrate"),
        (r"\bçöz\b|\bcoz\b|\bdenklem\b", "solve"),
        (r"\bçarpan\b|\bcarpan\b", "factor"),
        (r"\bsadeleştir\b|\bsadelestir\b", "simplify"),
        (r"\bgenişlet\b|\bgenislet\b", "expand"),
        (r"\bkök\b|\bkok\b|\bkarekök\b|\bkarekok\b", "sqrt"),
        (r"\bküpkök\b|\bkupkok\b", "cbrt"),
        (r"\bmutlak\b", "abs"),
        (r"\byuvarla\b", "round"),
        (r"\btavan\b", "ceil"),
        (r"\btaban\b", "floor"),
        (r"\bfaktöriyel\b|\bfaktoriyel\b", "factorial"),
        (r"\bkombinasyon\b", "comb"),
        (r"\bpermütasyon\b|\bpermutasyon\b", "perm"),
        (r"\bebob\b", "gcd"),
        (r"\bekok\b", "lcm"),
        (r"\btoplam\b", "sum"),
        (r"\bortalama\b|\bort\b", "mean"),
    ]
    for pat, repl in fn_map:
        s = re.sub(pat, repl, s, flags=re.IGNORECASE)

    # Turkish conversion keywords & common units
    s = re.sub(r"\b(kaç|kac|olarak|çevir|cevir)\b", "to", s, flags=re.IGNORECASE)
    unit_map = [
        (r"\bkm/sa\b|\bkm/saat\b", "km/h"),
        (r"\bm/sn\b", "m/s"),
        (r"\bsaat\b", "h"),
        (r"\bdakika\b|\bdk\b", "min"),
        (r"\bsaniye\b|\bsn\b", "s"),
        (r"\bmil\b", "mile"),
        (r"\binç\b|\binc\b", "inch"),
        (r"\blibre\b", "lb"),
        (r"\bons\b", "oz"),
        (r"\bderece\b", "deg"),
        (r"\bradyan\b", "rad"),
        (r"\bgram\b", "g"),
        (r"\blitre\b", "L"),
        (r"\bTL\b", "TRY"),
    ]
    for pat, repl in unit_map:
        s = re.sub(pat, repl, s, flags=re.IGNORECASE)

    return re.sub(r"\s+", " ", s).strip()


def cmd_qalc_info():
    qalc_bin = shutil.which("qalc")
    if not qalc_bin:
        return {"ok": True, "available": False, "version": ""}
    rc, out = run_cmd([qalc_bin, "--version"], timeout=1.5)
    ver = out.splitlines()[0].strip() if rc == 0 and out else ""
    return {"ok": True, "available": True, "version": ver}


def cmd_qalc(expr, angle="degrees", approx="auto", frac="auto"):
    qalc_bin = shutil.which("qalc")
    if not qalc_bin:
        return {"ok": False, "available": False, "error": "qalc not installed"}

    cleaned = _normalize_tr_qalc_expr(expr)
    if not cleaned:
        return {"ok": True, "available": True, "expr": "", "result": "0", "warnings": []}
    if len(cleaned) > 400:
        return {"ok": False, "available": True, "error": "İfade çok uzun"}

    angle_map = {
        "degrees": "degrees",
        "radians": "radians",
        "gradians": "gradians",
        "none": "none",
    }
    appr_map = {
        "auto": "auto",
        "exact": "exact",
        "approximate": "approximate",
        "dual": "dual",
    }
    frac_map = {
        "auto": "auto",
        "off": "off",
        "on": "on",
        "exact": "exact",
        "mixed": "mixed",
        "long": "long",
        "dual": "dual",
    }
    ang_val = angle_map.get(str(angle or "").lower(), "degrees")
    appr_val = appr_map.get(str(approx or "").lower(), "auto")
    frac_val = frac_map.get(str(frac or "").lower(), "auto")

    env = os.environ.copy()
    env["NO_COLOR"] = "1"
    env["TERM"] = "dumb"

    args = [
        qalc_bin,
        "-t",
        "+u8",
        "-s", f"angle {ang_val}",
        "-s", f"approximation {appr_val}",
        "-s", f"fractions {frac_val}",
        "--",
        cleaned,
    ]
    try:
        res = subprocess.run(
            args,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=3.0,
            env=env,
            check=False,
        )
    except subprocess.TimeoutExpired:
        return {"ok": False, "available": True, "expr": cleaned, "error": "Zaman aşımı"}
    except Exception as e:
        return {"ok": False, "available": True, "expr": cleaned, "error": str(e)}

    stdout_lines = [_strip_ansi(ln).strip() for ln in res.stdout.splitlines() if _strip_ansi(ln).strip()]
    stderr_lines = [_strip_ansi(ln).strip() for ln in res.stderr.splitlines() if _strip_ansi(ln).strip()]

    result_txt = " ".join(stdout_lines).strip()
    if not result_txt and stderr_lines:
        return {
            "ok": False,
            "available": True,
            "expr": cleaned,
            "error": stderr_lines[0],
            "warnings": stderr_lines,
        }
    return {
        "ok": res.returncode == 0 and bool(result_txt),
        "available": True,
        "expr": cleaned,
        "result": result_txt or "ERR",
        "warnings": stderr_lines,
        "error": "" if result_txt else "Hesaplanamadı",
    }


def cmd_qalc_rates():
    qalc_bin = shutil.which("qalc")
    if not qalc_bin:
        return {"ok": False, "available": False, "error": "qalc not installed"}
    env = os.environ.copy()
    env["NO_COLOR"] = "1"
    env["TERM"] = "dumb"
    try:
        res = subprocess.run(
            [qalc_bin, "-e", "-t", "+u8", "--", "1 USD to TRY"],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=8.0,
            env=env,
            check=False,
        )
        usd_try = _strip_ansi(res.stdout).strip()
        _, eur_try = run_cmd([qalc_bin, "-t", "+u8", "--", "1 EUR to TRY"], timeout=2.0)
        return {
            "ok": res.returncode == 0,
            "available": True,
            "usdTry": usd_try,
            "eurTry": _strip_ansi(eur_try).strip(),
        }
    except Exception as e:
        return {"ok": False, "available": True, "error": str(e)}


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
        sel = argv[1] if len(argv) >= 2 else ""
        out = cmd_media(selected_id=sel)
    elif c == "media-cmd" and len(argv) >= 2:
        sel = argv[2] if len(argv) >= 3 else ""
        out = cmd_media_action(argv[1], player_id=sel)
    elif c == "media-pos" and len(argv) >= 3:
        out = cmd_media_pos(argv[1], argv[2])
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
    elif c == "qalc-info":
        out = cmd_qalc_info()
    elif c == "qalc" and len(argv) >= 2:
        ang = argv[2] if len(argv) >= 3 else "degrees"
        app = argv[3] if len(argv) >= 4 else "auto"
        frc = argv[4] if len(argv) >= 5 else "auto"
        out = cmd_qalc(argv[1], angle=ang, approx=app, frac=frc)
    elif c == "qalc-rates":
        out = cmd_qalc_rates()
    elif c == "launch" and len(argv) >= 2:
        out = cmd_launch(argv[1])
    else:
        out = {"ok": False, "error": "unknown command"}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
