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
  qalc-plot <expr> [min] [max]  -> Sample y=f(x) points for plotting
  qalc-bases <expr>             -> Evaluate BIN / OCT / DEC / HEX forms
  powernet                      -> Battery, power profile, Bluetooth, Wi-Fi/Net
  powernet-profile <mode>       -> Set power-saver|balanced|performance
  bt-toggle <mac> <action>      -> Connect/disconnect Bluetooth device
  clipboard                     -> Read KDE Klipper history / clipboard
  clipboard-set <text>          -> Copy text to KDE Klipper / clipboard
  dnd <on|off|status>           -> Toggle KDE Do Not Disturb
  notify <title> <body> [sound] -> Desktop notification + optional sound
  ambient-state                 -> Active ambient sound channel volumes
  ambient-set <volumes_json>    -> Start/adjust/stop looping ambient WAV channels
  capture-screen                -> Capture region via Spectacle into captures dir
  export-report <name> <text>   -> Save Markdown/CSV report to Documents
  launch <key>                  -> Launch whitelisted KDE tool
"""

import base64
import glob
import hashlib
import html as html_lib
import json
import math
import os
import random
import re
import shlex
import shutil
import signal
import struct
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import wave

PREV_FILE = "/tmp/odak-hud-sys-prev.json"
NET_PREV_FILE = "/tmp/odak-hud-net-prev.json"
ART_CACHE_DIR = "/tmp/odak-hud-art"
AMBIENT_DIR = "/tmp/odak-hud-ambient"
AMBIENT_PID_FILE = "/tmp/odak-hud-ambient-pids.json"
BOOK_DIR = os.path.expanduser("~/.local/share/odak-hud/book")
BOOK_JSON_FILE = os.path.join(BOOK_DIR, "book.json")
BOOK_IMAGES_DIR = os.path.join(BOOK_DIR, "images")
BOOK_EXPORTS_DIR = os.path.join(BOOK_DIR, "exports")
ALLOWED_IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif", ".svg")

DEFAULT_BOOK_TAXONOMY = [
    {"name": "TYT Türkçe", "color": "#2563eb", "topics": [
        "Sözcükte ve Söz Öbeğinde Anlam", "Cümlede Anlam", "Paragrafta Anlam",
        "Ses - Yazım - Noktalama", "Sözcük Yapısı", "İsim Soylu Sözcükler",
        "Fiiller", "Sözcük Grupları ve Cümle Bilgisi"
    ]},
    {"name": "TYT Matematik", "color": "#7c3aed", "topics": [
        "Temel Kavramlar", "Bölme Bölünebilme / EBOB - EKOK", "Rasyonel Sayılar",
        "I ve II Bilinmeyenli Denklemler", "I ve II Bilinmeyenli Eşitsizlikler",
        "Mutlak Değer", "Üslü Sayılar", "Köklü Sayılar", "Oran Orantı",
        "Çarpanlara Ayırma", "Sayı Problemleri", "Kesir Problemleri",
        "Yaş Problemleri", "Yüzde Problemleri", "Karışım Problemleri",
        "Emek Problemleri", "Hız Problemleri", "Grafik Yorumlama",
        "Tanım ve Formül Kullanabilme", "Mantık", "Örüntülü Sayı Grupları", "Kümeler"
    ]},
    {"name": "TYT Geometri", "color": "#059669", "topics": [
        "Açılar", "Özel Üçgenler", "Alan", "Açıortay", "Kenarortay",
        "Benzerlik", "Açı-Kenar Bağıntıları", "Çokgenler",
        "Genel Dörtgenler ve Deltoid", "Paralelkenar", "Eşkenar Dörtgen",
        "Dikdörtgen", "Kare", "Yamuk"
    ]},
    {"name": "TYT Fizik", "color": "#d97706", "topics": [
        "Fizik Bilimine Giriş", "Madde ve Özellikleri", "Hareket", "Kuvvet",
        "İş, Güç ve Enerji", "Isı ve Sıcaklık", "Elektrostatik", "Elektrik",
        "Manyetizma", "Basınç", "Kaldırma Kuvveti", "Dalga Hareketi ve Yay Dalgası",
        "Su Dalgaları", "Ses ve Deprem Dalgaları", "Aydınlanma ve Gölge",
        "Işığın Yansıması ve Düzlem Aynalar", "Işığın Yansıması ve Küresel Aynalar",
        "Işığın Kırılması", "Mercekler, Prizma ve Renk", "Vektörler",
        "Bağıl Hareket", "Newton'ın Hareket Yasaları"
    ]},
    {"name": "TYT Kimya", "color": "#dc2626", "topics": [
        "Kimya Bilimi", "Atom ve Periyodik Sistem",
        "Kimyasal Türler Arası Etkileşimler", "Maddenin Halleri", "Doğa ve Kimya",
        "Kimyanın Temel Kanunları ve Kimyasal Hesaplamalar", "Karışımlar",
        "Asitler, Bazlar ve Tuzlar", "Kimya Her Yerde"
    ]},
    {"name": "TYT Biyoloji", "color": "#0891b2", "topics": [
        "Yaşam Bilimi Biyoloji", "Canlı Yapısındaki Bileşikler", "Hücre",
        "Canlıların Sınıflandırılması", "Canlı Alemleri",
        "Hücre Bölünmeleri ve Üreme", "Kalıtım",
        "Ekosistem Ekolojisi ve Güncel Çevre Sorunları"
    ]},
    {"name": "AYT Matematik", "color": "#7c3aed", "topics": [
        "Fonksiyonlar", "Polinomlar", "II. Dereceden Denklemler",
        "Parabol", "Eşitsizlikler", "Logaritma", "Diziler"
    ]},
    {"name": "AYT Fizik", "color": "#d97706", "topics": [
        "Bir ve İki Boyutta Hareket", "Bir Boyutta Sabit İvmeli Hareket",
        "Enerji", "İtme ve Çizgisel Momentum"
    ]},
    {"name": "AYT Kimya", "color": "#dc2626", "topics": [
        "Modern Atom Teorisi", "Gazlar", "Sıvı Çözeltiler ve Çözünürlük",
        "Kimyasal Tepkimelerde Enerji", "Kimyasal Tepkimelerde Hız",
        "Kimyasal Tepkimelerde Denge"
    ]},
    {"name": "AYT Biyoloji", "color": "#0891b2", "topics": [
        "İnsan Fizyolojisi", "Komünite ve Popülasyon Ekolojisi",
        "Genden Proteine", "Canlılarda Enerji Dönüşümleri"
    ]},
]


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


def _safe_float_eval(expr, x_val):
    safe_ns = {
        "x": float(x_val),
        "pi": math.pi,
        "e": math.e,
        "sin": math.sin,
        "cos": math.cos,
        "tan": math.tan,
        "asin": math.asin,
        "acos": math.acos,
        "atan": math.atan,
        "sinh": math.sinh,
        "cosh": math.cosh,
        "tanh": math.tanh,
        "sqrt": math.sqrt,
        "cbrt": lambda v: math.copysign(abs(v) ** (1.0 / 3.0), v),
        "abs": abs,
        "ln": math.log,
        "log": math.log10,
        "log10": math.log10,
        "log2": math.log2,
        "exp": math.exp,
        "floor": math.floor,
        "ceil": math.ceil,
        "round": round,
    }
    py_expr = expr.replace("^", "**")
    py_expr = re.sub(r"(\d)(x|\()", r"\1*\2", py_expr)
    py_expr = re.sub(r"(\))(x|\d|\()", r"\1*\2", py_expr)
    val = eval(py_expr, {"__builtins__": {}}, safe_ns)
    if isinstance(val, (int, float)) and math.isfinite(val):
        return float(val)
    return None


def cmd_qalc_plot(expr, xmin_raw="-10", xmax_raw="10", samples_raw="65"):
    try:
        xmin = float(str(xmin_raw).replace(",", "."))
    except Exception:
        xmin = -10.0
    try:
        xmax = float(str(xmax_raw).replace(",", "."))
    except Exception:
        xmax = 10.0
    if xmin >= xmax:
        xmax = xmin + 10.0
    try:
        samples = max(21, min(121, int(samples_raw)))
    except Exception:
        samples = 65

    cleaned = _normalize_tr_qalc_expr(expr)
    if not cleaned:
        return {"ok": False, "error": "Boş ifade", "points": []}
    if len(cleaned) > 300:
        return {"ok": False, "error": "İfade çok uzun", "points": []}

    # Strip trailing = 0 if equation passed
    if "=" in cleaned and not any(k in cleaned for k in ("solve", "diff", "integrate")):
        parts = cleaned.split("=", 1)
        cleaned = f"({parts[0]}) - ({parts[1]})"

    qalc_bin = shutil.which("qalc")
    symbolic_expr = cleaned
    if qalc_bin and any(k in cleaned for k in ("diff(", "integrate(", "simplify(", "expand(", "factor(")):
        env = os.environ.copy()
        env["NO_COLOR"] = "1"
        env["TERM"] = "dumb"
        try:
            sres = subprocess.run(
                [qalc_bin, "-t", "+u8", "-s", "approximation approximate", "--", cleaned],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=2.5,
                env=env,
                check=False,
            )
            slines = [_strip_ansi(ln).strip() for ln in sres.stdout.splitlines() if _strip_ansi(ln).strip()]
            if slines:
                cand = slines[0].split("≈")[0].strip()
                if cand and not any(errw in cand.lower() for errw in ("error", "warning")):
                    symbolic_expr = _normalize_tr_qalc_expr(cand)
        except Exception:
            pass

    xs = [xmin + (xmax - xmin) * i / (samples - 1) for i in range(samples)]
    ys = [None] * samples

    if qalc_bin:
        batch_lines = []
        for xv in xs:
            rep = f"({xv:.6g})"
            sub = re.sub(r"\bx\b", rep, symbolic_expr)
            batch_lines.append(sub)
        env = os.environ.copy()
        env["NO_COLOR"] = "1"
        env["TERM"] = "dumb"
        try:
            proc = subprocess.run(
                [qalc_bin, "-t", "+u8", "-s", "approximation approximate", "-s", "angle radians", "-f", "-"],
                input="\n".join(batch_lines) + "\n",
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=4.0,
                env=env,
                check=False,
            )
            out_lines = proc.stdout.splitlines()
            if len(out_lines) >= samples:
                for idx in range(samples):
                    raw_v = _strip_ansi(out_lines[idx]).strip()
                    m = re.match(r"^[-+]?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?", raw_v.replace("−", "-").replace(",", "."))
                    if m:
                        try:
                            fv = float(m.group(0))
                            if math.isfinite(fv) and abs(fv) < 1e7:
                                ys[idx] = fv
                        except Exception:
                            pass
        except Exception:
            pass

    # Fallback / fill missing with Python math evaluator
    for idx, xv in enumerate(xs):
        if ys[idx] is None:
            try:
                fv = _safe_float_eval(symbolic_expr, xv)
                if fv is not None and abs(fv) < 1e7:
                    ys[idx] = fv
            except Exception:
                pass

    valid = [y for y in ys if y is not None]
    if not valid:
        return {"ok": False, "error": "Grafik noktaları hesaplanamadı", "expr": symbolic_expr, "points": []}
    ymin = min(valid)
    ymax = max(valid)
    if abs(ymax - ymin) < 1e-9:
        ymin -= 1.0
        ymax += 1.0
    points = [{"x": round(xs[i], 5), "y": (round(ys[i], 6) if ys[i] is not None else None)} for i in range(samples)]
    return {
        "ok": True,
        "expr": symbolic_expr,
        "xmin": xmin,
        "xmax": xmax,
        "ymin": ymin,
        "ymax": ymax,
        "points": points,
    }


def cmd_qalc_bases(expr):
    cleaned = _normalize_tr_qalc_expr(expr)
    if not cleaned:
        return {"ok": True, "dec": "0", "hex": "0x0", "bin": "0b0", "oct": "0o0"}
    val = None
    qalc_bin = shutil.which("qalc")
    if qalc_bin:
        env = os.environ.copy()
        env["NO_COLOR"] = "1"
        env["TERM"] = "dumb"
        try:
            res = subprocess.run(
                [qalc_bin, "-t", "+u8", "-s", "approximation approximate", "--", cleaned],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=2.0,
                env=env,
                check=False,
            )
            txt = _strip_ansi(res.stdout).strip().replace(" ", "")
            m = re.match(r"^([-+]?\d+(?:\.\d+)?)", txt.replace("−", "-"))
            if m:
                val = int(round(float(m.group(1))))
        except Exception:
            val = None
    if val is None:
        try:
            s = cleaned.lower().strip()
            if s.startswith("0x"):
                val = int(s, 16)
            elif s.startswith("0b"):
                val = int(s, 2)
            elif s.startswith("0o"):
                val = int(s, 8)
            else:
                fv = _safe_float_eval(cleaned, 0.0)
                if fv is not None:
                    val = int(round(fv))
        except Exception:
            val = None
    if val is None:
        return {"ok": False, "error": "Tam sayıya dönüştürülemedi"}
    sign = "-" if val < 0 else ""
    av = abs(val)
    return {
        "ok": True,
        "dec": str(val),
        "hex": f"{sign}0x{av:X}",
        "bin": f"{sign}0b{av:b}",
        "oct": f"{sign}0o{av:o}",
    }


def cmd_powernet():
    # 1. Battery status (/sys/class/power_supply/BAT*)
    battery = {"present": False, "percent": 0, "status": "AC", "minutesLeft": -1}
    bats = sorted(glob.glob("/sys/class/power_supply/BAT*"))
    if bats:
        b = bats[0]
        cap = read_int(os.path.join(b, "capacity"))
        status = read_text(os.path.join(b, "status")) or "Unknown"
        if cap is not None:
            battery["present"] = True
            battery["percent"] = max(0, min(100, cap))
            battery["status"] = status
            e_now = read_int(os.path.join(b, "energy_now")) or read_int(os.path.join(b, "charge_now"))
            e_full = read_int(os.path.join(b, "energy_full")) or read_int(os.path.join(b, "charge_full"))
            p_now = read_int(os.path.join(b, "power_now")) or read_int(os.path.join(b, "current_now"))
            if p_now and p_now > 0 and e_now is not None:
                if status.lower() == "discharging":
                    battery["minutesLeft"] = int(round((e_now / p_now) * 60))
                elif status.lower() == "charging" and e_full and e_full > e_now:
                    battery["minutesLeft"] = int(round(((e_full - e_now) / p_now) * 60))

    # 2. Power profile (powerprofilesctl)
    power_prof = {"available": False, "active": "balanced", "profiles": []}
    ppctl = shutil.which("powerprofilesctl")
    if ppctl:
        rc, cur = run_cmd([ppctl, "get"], timeout=1.5)
        if rc == 0 and cur:
            power_prof["available"] = True
            power_prof["active"] = cur.strip()
        rc_l, lst = run_cmd([ppctl, "list"], timeout=1.5)
        if rc_l == 0 and lst:
            found_p = []
            for ln in lst.splitlines():
                m = re.match(r"^\s*\*?\s*([a-z0-9-]+):\s*$", ln)
                if m:
                    found_p.append(m.group(1))
            if found_p:
                power_prof["profiles"] = found_p

    # 3. Bluetooth paired devices
    bt = {"available": False, "powered": False, "devices": []}
    btctl = shutil.which("bluetoothctl")
    if btctl:
        bt["available"] = True
        rc_s, show_out = run_cmd([btctl, "show"], timeout=1.5)
        if rc_s == 0:
            bt["powered"] = "Powered: yes" in show_out
        rc_c, conn_out = run_cmd([btctl, "devices", "Connected"], timeout=1.5)
        conn_macs = set()
        if rc_c == 0 and conn_out:
            for ln in conn_out.splitlines():
                m = re.match(r"^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$", ln.strip())
                if m:
                    conn_macs.add(m.group(1).upper())
        rc_d, dev_out = run_cmd([btctl, "devices", "Paired"], timeout=1.5)
        if rc_d != 0 or not dev_out:
            rc_d, dev_out = run_cmd([btctl, "devices"], timeout=1.5)
        if rc_d == 0 and dev_out:
            for ln in dev_out.splitlines():
                m = re.match(r"^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$", ln.strip())
                if not m:
                    continue
                mac = m.group(1).upper()
                name = m.group(2).strip()
                is_conn = mac in conn_macs
                if not conn_macs:
                    _, info_out = run_cmd([btctl, "info", mac], timeout=1.2)
                    is_conn = "Connected: yes" in info_out
                bt["devices"].append({"mac": mac, "name": name, "connected": is_conn})

    # 4. Network Wi-Fi + RX/TX speed
    net = {"ssid": "", "signal": 0, "iface": "", "rxBps": 0.0, "txBps": 0.0}
    nmcli = shutil.which("nmcli")
    if nmcli:
        rc_w, w_out = run_cmd([nmcli, "-t", "-f", "ACTIVE,SSID,SIGNAL", "dev", "wifi"], timeout=1.5)
        if rc_w == 0 and w_out:
            for ln in w_out.splitlines():
                if ln.startswith("yes:"):
                    parts = ln.split(":")
                    if len(parts) >= 3:
                        net["ssid"] = parts[1]
                        try:
                            net["signal"] = int(parts[2])
                        except Exception:
                            pass
                    break
    rx_tot, tx_tot = 0, 0
    best_iface = ""
    best_bytes = -1
    for ln in read_text("/proc/net/dev").splitlines()[2:]:
        if ":" not in ln:
            continue
        iface, rest = ln.split(":", 1)
        iface = iface.strip()
        if iface == "lo" or iface.startswith(("docker", "br-", "veth")):
            continue
        cols = rest.split()
        if len(cols) >= 9:
            try:
                rx = int(cols[0])
                tx = int(cols[8])
                rx_tot += rx
                tx_tot += tx
                if rx + tx > best_bytes:
                    best_bytes = rx + tx
                    best_iface = iface
            except Exception:
                pass
    net["iface"] = best_iface
    now = time.time()
    prev = {}
    try:
        with open(NET_PREV_FILE, "r", encoding="utf-8") as f:
            prev = json.load(f)
    except Exception:
        prev = {}
    if prev.get("ts") and now > prev["ts"]:
        dt = now - prev["ts"]
        if rx_tot >= prev.get("rx", rx_tot):
            net["rxBps"] = (rx_tot - prev.get("rx", rx_tot)) / dt
        if tx_tot >= prev.get("tx", tx_tot):
            net["txBps"] = (tx_tot - prev.get("tx", tx_tot)) / dt
    try:
        with open(NET_PREV_FILE, "w", encoding="utf-8") as f:
            json.dump({"ts": now, "rx": rx_tot, "tx": tx_tot}, f)
    except Exception:
        pass

    return {"ok": True, "battery": battery, "powerProfile": power_prof, "bluetooth": bt, "network": net}


def cmd_powernet_profile(mode):
    if mode not in ("power-saver", "balanced", "performance"):
        return {"ok": False, "error": "invalid profile"}
    ppctl = shutil.which("powerprofilesctl")
    if not ppctl:
        return {"ok": False, "error": "powerprofilesctl not installed"}
    rc, _ = run_cmd([ppctl, "set", mode], timeout=2.0)
    return {"ok": rc == 0, "active": mode}


def cmd_bt_toggle(mac, action):
    if not re.match(r"^[0-9A-Fa-f:]{17}$", mac) or action not in ("connect", "disconnect"):
        return {"ok": False, "error": "invalid args"}
    btctl = shutil.which("bluetoothctl")
    if not btctl:
        return {"ok": False, "error": "bluetoothctl not found"}
    rc, out = run_cmd([btctl, action, mac], timeout=6.0)
    return {"ok": rc == 0, "output": out}


def cmd_clipboard():
    items = []
    seen = set()
    qdbus = find_dbus_tool()
    if qdbus:
        for i in range(18):
            rc, txt = run_cmd([qdbus, "org.kde.klipper", "/klipper", "getClipboardHistoryItem", str(i)], timeout=0.6)
            if rc != 0:
                break
            clean = txt.strip()
            if not clean:
                continue
            if clean not in seen:
                seen.add(clean)
                items.append(clean[:600])
    if not items:
        for cmd in (["wl-paste", "--no-newline"], ["xclip", "-o", "-selection", "clipboard"], ["xsel", "-ob"]):
            if shutil.which(cmd[0]):
                rc, txt = run_cmd(cmd, timeout=1.0)
                if rc == 0 and txt.strip():
                    items.append(txt.strip()[:600])
                    break
    return {"ok": True, "items": items}


def cmd_clipboard_set(text):
    raw = str(text or "")
    qdbus = find_dbus_tool()
    if qdbus:
        rc, _ = run_cmd([qdbus, "org.kde.klipper", "/klipper", "setClipboardContents", raw], timeout=1.2)
        if rc == 0:
            return {"ok": True}
    for cmd in (["wl-copy"], ["xclip", "-i", "-selection", "clipboard"], ["xsel", "-ib"]):
        if shutil.which(cmd[0]):
            try:
                subprocess.run(cmd, input=raw, text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1.2, check=False)
                return {"ok": True}
            except Exception:
                pass
    return {"ok": False, "error": "no clipboard tool found"}


def cmd_dnd(mode):
    qdbus = find_dbus_tool()
    if mode == "toggle" and qdbus:
        rc_g, out_g = run_cmd([
            qdbus,
            "org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.DBus.Properties.Get",
            "org.freedesktop.Notifications",
            "Inhibited",
        ], timeout=1.2)
        cur = out_g.strip().lower() == "true" if rc_g == 0 else False
        mode = "off" if cur else "on"
    if mode in ("on", "off") and qdbus:
        val = "true" if mode == "on" else "false"
        rc, _ = run_cmd([
            qdbus,
            "org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.DBus.Properties.Set",
            "org.freedesktop.Notifications",
            "Inhibited",
            val,
        ], timeout=1.2)
        return {"ok": rc == 0, "inhibited": mode == "on"}
    if qdbus:
        rc, out = run_cmd([
            qdbus,
            "org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.DBus.Properties.Get",
            "org.freedesktop.Notifications",
            "Inhibited",
        ], timeout=1.2)
        return {"ok": rc == 0, "inhibited": out.strip().lower() == "true"}
    return {"ok": False, "inhibited": False}


def cmd_audio_toggle_default():
    wp = shutil.which("wpctl")
    if wp:
        rc, _ = run_cmd([wp, "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"], timeout=1.5)
        return {"ok": rc == 0}
    pa = shutil.which("pactl")
    if pa:
        rc, _ = run_cmd([pa, "set-sink-mute", "@DEFAULT_SINK@", "toggle"], timeout=1.5)
        return {"ok": rc == 0}
    return {"ok": False, "error": "Ses kontrol aracı (wpctl/pactl) bulunamadı"}


def cmd_lock_screen():
    qdbus = find_dbus_tool()
    if qdbus:
        rc, _ = run_cmd([qdbus, "org.freedesktop.ScreenSaver", "/ScreenSaver", "Lock"], timeout=2.0)
        if rc == 0:
            return {"ok": True}
    if shutil.which("loginctl"):
        rc, _ = run_cmd(["loginctl", "lock-session"], timeout=2.0)
        return {"ok": rc == 0}
    return {"ok": False, "error": "Ekran kilitleme servisi bulunamadı"}


def cmd_deck_launch(raw_cmd):
    clean = str(raw_cmd or "").strip()
    if not clean:
        return {"ok": False, "error": "Boş komut"}
    if clean.startswith(("https://", "http://", "file://")):
        opener = shutil.which("xdg-open") or shutil.which("kde-open")
        if not opener:
            return {"ok": False, "error": "xdg-open bulunamadı"}
        try:
            subprocess.Popen([opener, clean], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            return {"ok": True, "launched": clean}
        except Exception as e:
            return {"ok": False, "error": str(e)}
    try:
        tokens = shlex.split(clean)
    except Exception:
        return {"ok": False, "error": "Geçersiz komut sözdizimi"}
    if not tokens:
        return {"ok": False, "error": "Boş komut"}
    exe = tokens[0]
    resolved = exe if os.path.isabs(exe) and os.access(exe, os.X_OK) else shutil.which(exe)
    if not resolved:
        return {"ok": False, "error": f"Komut bulunamadı: {exe}"}
    try:
        subprocess.Popen([resolved] + tokens[1:], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "launched": exe}
    except Exception as e:
        return {"ok": False, "error": str(e)}


def cmd_notify(title, body, sound="0"):
    if shutil.which("notify-send"):
        run_cmd(["notify-send", "-a", "Odak HUD", str(title or "Odak HUD"), str(body or "")], timeout=1.5)
    if str(sound) == "1":
        if shutil.which("canberra-gtk-play"):
            try:
                subprocess.Popen(["canberra-gtk-play", "-i", "complete"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            except Exception:
                pass
        else:
            snd = "/usr/share/sounds/freedesktop/stereo/complete.oga"
            player = shutil.which("paplay") or shutil.which("pw-play")
            if player and os.path.exists(snd):
                try:
                    subprocess.Popen([player, snd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                except Exception:
                    pass
    return {"ok": True}


def _ensure_ambient_wav(channel):
    os.makedirs(AMBIENT_DIR, exist_ok=True)
    path = os.path.join(AMBIENT_DIR, f"{channel}.wav")
    if os.path.exists(path) and os.path.getsize(path) > 1000:
        return path
    sr = 22050
    dur = 4
    n = sr * dur
    rng = random.Random(hash(channel) & 0xFFFFFFFF)
    samples = [0.0] * n
    lp = 0.0
    lp2 = 0.0
    b_state = 0.0
    for i in range(n):
        w = rng.uniform(-1.0, 1.0)
        if channel == "white":
            v = w * 0.28
        elif channel == "brown":
            b_state = (b_state + 0.03 * w) / 1.03
            v = max(-0.9, min(0.9, b_state * 3.2))
        elif channel == "rain":
            lp = lp * 0.84 + w * 0.16
            droplet = (rng.uniform(-0.35, 0.35) if rng.random() < 0.002 else 0.0)
            v = max(-0.9, min(0.9, lp * 1.4 + droplet * 0.45 + w * 0.06))
        elif channel == "fireplace":
            b_state = (b_state + 0.04 * w) / 1.04
            crackle = (rng.uniform(0.3, 0.8) * (1 if rng.random() < 0.5 else -1)) if rng.random() < 0.003 else 0.0
            v = max(-0.9, min(0.9, b_state * 2.4 + crackle * 0.55))
        else:  # cafe warm murmur
            lp = lp * 0.92 + w * 0.08
            lp2 = lp2 * 0.97 + lp * 0.03
            swell = 0.65 + 0.35 * math.sin(2.0 * math.pi * i / (sr * 2.0))
            v = max(-0.9, min(0.9, (lp * 0.6 + lp2 * 1.8) * swell))
        samples[i] = v

    # Crossfade loop boundaries (first/last 2000 samples) for seamless playback
    fade = 2000
    for i in range(fade):
        t = i / float(fade)
        blended = samples[i] * t + samples[n - fade + i] * (1.0 - t)
        samples[i] = blended
        samples[n - fade + i] = blended

    pcm = bytearray()
    for s in samples:
        iv = max(-32767, min(32767, int(s * 32767)))
        pcm.extend(struct.pack("<h", iv))

    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(bytes(pcm))
    return path


def _load_ambient_state():
    try:
        with open(AMBIENT_PID_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            if isinstance(data, dict):
                return data
    except Exception:
        pass
    return {"volumes": {"rain": 0, "cafe": 0, "fireplace": 0, "white": 0, "brown": 0}, "pids": {}}


def _kill_pid(pid):
    try:
        os.killpg(int(pid), signal.SIGTERM)
    except Exception:
        try:
            os.kill(int(pid), signal.SIGTERM)
        except Exception:
            pass


def cmd_ambient_state():
    st = _load_ambient_state()
    vols = st.get("volumes", {})
    pids = st.get("pids", {})
    alive = {}
    for ch, pid in list(pids.items()):
        try:
            os.kill(int(pid), 0)
            alive[ch] = pid
        except Exception:
            vols[ch] = 0
    return {"ok": True, "volumes": vols, "activeCount": len(alive)}


def cmd_ambient_set(volumes_json):
    try:
        req = json.loads(volumes_json)
    except Exception:
        return {"ok": False, "error": "invalid json"}
    if not isinstance(req, dict):
        return {"ok": False, "error": "invalid payload"}

    st = _load_ambient_state()
    old_pids = st.get("pids", {})
    old_vols = st.get("volumes", {})
    channels = ("rain", "cafe", "fireplace", "white", "brown")

    ffplay_bin = shutil.which("ffplay")
    pw_bin = shutil.which("pw-play")
    pa_bin = shutil.which("paplay")
    ap_bin = shutil.which("aplay")

    new_pids = {}
    new_vols = {}

    for ch in channels:
        target = max(0, min(100, int(req.get(ch, old_vols.get(ch, 0)) or 0)))
        new_vols[ch] = target
        prev_v = int(old_vols.get(ch, 0) or 0)
        old_pid = old_pids.get(ch)

        if target == 0:
            if old_pid:
                _kill_pid(old_pid)
            continue

        # Keep existing process running if volume unchanged and still alive
        still_alive = False
        if old_pid and prev_v == target:
            try:
                os.kill(int(old_pid), 0)
                still_alive = True
            except Exception:
                still_alive = False
        if still_alive:
            new_pids[ch] = old_pid
            continue

        if old_pid:
            _kill_pid(old_pid)

        wav_path = _ensure_ambient_wav(ch)
        proc = None
        if ffplay_bin:
            proc = subprocess.Popen(
                [ffplay_bin, "-nodisp", "-loglevel", "quiet", "-loop", "0", "-volume", str(target), wav_path],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True,
            )
        elif pw_bin:
            vol_f = f"{max(0.01, target / 100.0):.2f}"
            proc = subprocess.Popen(
                ["sh", "-c", f'while true; do "{pw_bin}" --volume {vol_f} "{wav_path}" || exit 0; done'],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True,
            )
        elif pa_bin:
            vol_i = str(int(round(65536 * (target / 100.0))))
            proc = subprocess.Popen(
                ["sh", "-c", f'while true; do "{pa_bin}" --volume={vol_i} "{wav_path}" || exit 0; done'],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True,
            )
        elif ap_bin:
            proc = subprocess.Popen(
                ["sh", "-c", f'while true; do "{ap_bin}" -q "{wav_path}" || exit 0; done'],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True,
            )
        if proc:
            new_pids[ch] = proc.pid

    try:
        with open(AMBIENT_PID_FILE, "w", encoding="utf-8") as f:
            json.dump({"volumes": new_vols, "pids": new_pids}, f)
    except Exception:
        pass
    return {"ok": True, "volumes": new_vols, "activeCount": len(new_pids)}


def cmd_capture_screen():
    out_dir = os.path.expanduser("~/.local/share/odak-hud/captures")
    os.makedirs(out_dir, exist_ok=True)
    ts = time.strftime("%Y%m%d_%H%M%S")
    out_path = os.path.join(out_dir, f"odak_{ts}.png")
    spectacle = shutil.which("spectacle")
    if spectacle:
        res = subprocess.run([spectacle, "-b", "-n", "-r", "-o", out_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=45, check=False)
        if res.returncode == 0 and os.path.exists(out_path) and os.path.getsize(out_path) > 0:
            return {"ok": True, "path": out_path, "fileUrl": "file://" + out_path}
        return {"ok": False, "error": "Ekran görüntüsü alınamadı veya iptal edildi"}
    return {"ok": False, "error": "KDE Spectacle bulunamadı"}


def cmd_export_report(filename, content):
    safe_name = re.sub(r"[^A-Za-z0-9._-]", "_", os.path.basename(str(filename or "odak-rapor.md")))
    if not (safe_name.endswith(".md") or safe_name.endswith(".csv")):
        safe_name += ".md"
    for cand in ("~/Belgeler", "~/Documents", "~"):
        d = os.path.expanduser(cand)
        if os.path.isdir(d):
            target = os.path.join(d, safe_name)
            with open(target, "w", encoding="utf-8") as f:
                f.write(str(content or ""))
            return {"ok": True, "path": target}
    return {"ok": False, "error": "Kayıt klasörü bulunamadı"}


def cmd_compact_step(action, delta_raw):
    try:
        delta = int(delta_raw)
    except Exception:
        delta = 5
    if action == "volume":
        wp = shutil.which("wpctl")
        if wp:
            step = f"{abs(delta)}%+" if delta > 0 else f"{abs(delta)}%-"
            rc, _ = run_cmd([wp, "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", step], timeout=1.5)
            return {"ok": rc == 0}
        pa = shutil.which("pactl")
        if pa:
            step = f"+{abs(delta)}%" if delta > 0 else f"-{abs(delta)}%"
            rc, _ = run_cmd([pa, "set-sink-volume", "@DEFAULT_SINK@", step], timeout=1.5)
            return {"ok": rc == 0}
        return {"ok": False, "error": "no audio control"}
    if action == "brightness":
        st = cmd_power(force_ddc=False, refresh_cache=False)
        disps = st.get("displays", [])
        if disps:
            d0 = disps[0]
            nxt = max(5, min(100, int(d0.get("percent", 50)) + delta))
            return cmd_power_bright(d0["id"], nxt, osd_mode="0")
        return {"ok": False, "error": "no displays"}
    return {"ok": True}


def _book_slug(prefix, raw):
    tr_map = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")
    s = str(raw or "").translate(tr_map).lower()
    s = re.sub(r"[^a-z0-9]+", "_", s).strip("_")
    h = hashlib.sha1(str(raw or "").encode("utf-8", errors="ignore")).hexdigest()[:6]
    return f"{prefix}_{s[:24]}_{h}" if s else f"{prefix}_{h}"


def _book_uid(prefix):
    return f"{prefix}_{int(time.time() * 1000)}_{random.randint(100, 999)}"


def _book_safe_filename(name):
    base = os.path.basename(str(name or ""))
    if not base or base in (".", ".."):
        return ""
    if not re.match(r"^[A-Za-z0-9._-]+$", base):
        return ""
    return base


def _book_ensure_dirs():
    os.makedirs(BOOK_IMAGES_DIR, exist_ok=True)
    os.makedirs(BOOK_EXPORTS_DIR, exist_ok=True)


def _book_seed_data():
    now_ms = int(time.time() * 1000)
    subjects = []
    topics = []
    for s in DEFAULT_BOOK_TAXONOMY:
        sid = _book_slug("tax_s", s["name"])
        subjects.append({"id": sid, "name": s["name"], "color": s["color"], "updatedAt": now_ms})
        for t_name in s["topics"]:
            tid = _book_slug("tax_t", f"{s['name']}_{t_name}")
            topics.append({"id": tid, "subjectId": sid, "name": t_name, "updatedAt": now_ms})
    return {
        "version": 2,
        "subjects": subjects,
        "topics": topics,
        "tests": [],
        "questions": [],
        "notes": [],
    }


def _book_norm_name(raw):
    s = " ".join(str(raw or "").strip().split())
    return s.replace("İ", "i").replace("I", "ı").lower()


def _book_dedupe_in_place(data):
    """Merge duplicate subjects, topics, tests, and notes sharing the same normalized name.
    Returns True if data was modified."""
    changed = False

    # Count references so we keep the richest (most populated) IDs as canonical
    sub_score = {}
    top_score = {}
    test_score = {}
    for q in data.get("questions", []):
        if not isinstance(q, dict):
            continue
        sid = str(q.get("subjectId", ""))
        tid = str(q.get("topicId", ""))
        tst = str(q.get("testId", ""))
        if sid:
            sub_score[sid] = sub_score.get(sid, 0) + 10
        if tid:
            top_score[tid] = top_score.get(tid, 0) + 10
        if tst:
            test_score[tst] = test_score.get(tst, 0) + 10
    for n in data.get("notes", []):
        if not isinstance(n, dict):
            continue
        weight = 0
        if str(n.get("content", "")).strip():
            weight += 5
        weight += len(n.get("images", []) or []) * 2
        weight += len(n.get("folders", []) or []) * 2
        if weight > 0:
            tid = str(n.get("topicId", ""))
            sid = str(n.get("subjectId", ""))
            if tid:
                top_score[tid] = top_score.get(tid, 0) + weight
            if sid:
                sub_score[sid] = sub_score.get(sid, 0) + weight
    for tst_obj in data.get("tests", []):
        if isinstance(tst_obj, dict) and tst_obj.get("topicId"):
            tid = str(tst_obj["topicId"])
            top_score[tid] = top_score.get(tid, 0) + 1

    # 1. Deduplicate subjects by normalized name
    sub_groups = {}
    sub_order = []
    for idx, s in enumerate(data.get("subjects", [])):
        if not isinstance(s, dict):
            changed = True
            continue
        key = _book_norm_name(s.get("name", ""))
        if not key:
            continue
        if key not in sub_groups:
            sub_groups[key] = []
            sub_order.append(key)
        sub_groups[key].append((idx, s))

    sub_map = {}
    new_subjects = []
    for key in sub_order:
        entries = sub_groups[key]
        if len(entries) > 1:
            changed = True
        # Highest score wins; ties prefer earlier entry (keeps default order clean)
        best_idx, best = max(entries, key=lambda pair: (sub_score.get(str(pair[1].get("id", "")), 0), -pair[0]))
        best_id = str(best.get("id", ""))
        if not best.get("color"):
            for _, other in entries:
                if other.get("color"):
                    best["color"] = other["color"]
                    break
        for _, other in entries:
            oid = str(other.get("id", ""))
            if oid and oid != best_id:
                sub_map[oid] = best_id
        new_subjects.append(best)
    if len(new_subjects) != len(data.get("subjects", [])):
        changed = True
    data["subjects"] = new_subjects

    # Remap subjectId on topics, questions, and notes
    for t in data.get("topics", []):
        if isinstance(t, dict) and str(t.get("subjectId", "")) in sub_map:
            t["subjectId"] = sub_map[str(t["subjectId"])]
            changed = True
    for q in data.get("questions", []):
        if isinstance(q, dict) and str(q.get("subjectId", "")) in sub_map:
            q["subjectId"] = sub_map[str(q["subjectId"])]
            changed = True
    for n in data.get("notes", []):
        if isinstance(n, dict) and str(n.get("subjectId", "")) in sub_map:
            n["subjectId"] = sub_map[str(n["subjectId"])]
            changed = True

    # 2. Deduplicate topics by (canonical subjectId, normalized topic name)
    top_groups = {}
    top_order = []
    for idx, t in enumerate(data.get("topics", [])):
        if not isinstance(t, dict):
            changed = True
            continue
        t_name = _book_norm_name(t.get("name", ""))
        if not t_name:
            continue
        key = (str(t.get("subjectId", "")), t_name)
        if key not in top_groups:
            top_groups[key] = []
            top_order.append(key)
        top_groups[key].append((idx, t))

    top_map = {}
    new_topics = []
    top_to_sub = {}
    for key in top_order:
        entries = top_groups[key]
        if len(entries) > 1:
            changed = True
        best_idx, best = max(entries, key=lambda pair: (top_score.get(str(pair[1].get("id", "")), 0), -pair[0]))
        best_id = str(best.get("id", ""))
        top_to_sub[best_id] = str(best.get("subjectId", ""))
        for _, other in entries:
            oid = str(other.get("id", ""))
            if oid and oid != best_id:
                top_map[oid] = best_id
        new_topics.append(best)
    if len(new_topics) != len(data.get("topics", [])):
        changed = True
    data["topics"] = new_topics

    # Remap topicId on tests, questions, and notes
    for tst_obj in data.get("tests", []):
        if isinstance(tst_obj, dict) and str(tst_obj.get("topicId", "")) in top_map:
            tst_obj["topicId"] = top_map[str(tst_obj["topicId"])]
            changed = True
    for q in data.get("questions", []):
        if not isinstance(q, dict):
            continue
        tid = str(q.get("topicId", ""))
        if tid in top_map:
            tid = top_map[tid]
            q["topicId"] = tid
            changed = True
        if tid in top_to_sub and str(q.get("subjectId", "")) != top_to_sub[tid]:
            q["subjectId"] = top_to_sub[tid]
            changed = True

    # 3. Deduplicate tests by (canonical topicId, normalized test name)
    test_groups = {}
    test_order = []
    for idx, tst_obj in enumerate(data.get("tests", [])):
        if not isinstance(tst_obj, dict):
            changed = True
            continue
        tst_name = _book_norm_name(tst_obj.get("name", ""))
        if not tst_name:
            continue
        key = (str(tst_obj.get("topicId", "")), tst_name)
        if key not in test_groups:
            test_groups[key] = []
            test_order.append(key)
        test_groups[key].append((idx, tst_obj))

    test_map = {}
    new_tests = []
    for key in test_order:
        entries = test_groups[key]
        if len(entries) > 1:
            changed = True
        best_idx, best = max(entries, key=lambda pair: (test_score.get(str(pair[1].get("id", "")), 0), -pair[0]))
        best_id = str(best.get("id", ""))
        for _, other in entries:
            oid = str(other.get("id", ""))
            if oid and oid != best_id:
                test_map[oid] = best_id
        new_tests.append(best)
    if len(new_tests) != len(data.get("tests", [])):
        changed = True
    data["tests"] = new_tests

    for q in data.get("questions", []):
        if isinstance(q, dict) and str(q.get("testId", "")) in test_map:
            q["testId"] = test_map[str(q["testId"])]
            changed = True

    # 4. Merge duplicate notes sharing canonical topicId
    merged_notes = []
    note_by_tid = {}
    for n in data.get("notes", []):
        if not isinstance(n, dict) or not n.get("topicId"):
            continue
        tid = str(n["topicId"])
        if tid in top_map:
            tid = top_map[tid]
            n["topicId"] = tid
            changed = True
        if tid in top_to_sub and str(n.get("subjectId", "")) != top_to_sub[tid]:
            n["subjectId"] = top_to_sub[tid]
            changed = True
        if tid not in note_by_tid:
            note_by_tid[tid] = n
            merged_notes.append(n)
        else:
            changed = True
            existing = note_by_tid[tid]
            ex_txt = str(existing.get("content", "")).strip()
            in_txt = str(n.get("content", "")).strip()
            if in_txt and not ex_txt:
                existing["content"] = str(n.get("content", ""))
            elif in_txt and ex_txt and in_txt != ex_txt and in_txt not in ex_txt:
                existing["content"] = ex_txt + "\n\n" + in_txt
            cur_imgs = list(existing.get("images", []) or [])
            for img in (n.get("images", []) or []):
                if img not in cur_imgs:
                    cur_imgs.append(img)
            existing["images"] = cur_imgs
            cur_flds = list(existing.get("folders", []) or [])
            cur_fids = {str(f.get("id", "")) for f in cur_flds if isinstance(f, dict)}
            for fld in (n.get("folders", []) or []):
                if isinstance(fld, dict) and str(fld.get("id", "")) not in cur_fids:
                    cur_flds.append(fld)
                    cur_fids.add(str(fld.get("id", "")))
            existing["folders"] = cur_flds
    if len(merged_notes) != len(data.get("notes", [])):
        changed = True
    data["notes"] = merged_notes

    return changed


def _book_load_raw():
    _book_ensure_dirs()
    if not os.path.exists(BOOK_JSON_FILE):
        data = _book_seed_data()
        _book_save_raw(data)
        return data
    try:
        with open(BOOK_JSON_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            raise ValueError("invalid book root")
    except Exception:
        data = _book_seed_data()
        _book_save_raw(data)
    data.setdefault("version", 2)
    data.setdefault("subjects", [])
    data.setdefault("topics", [])
    data.setdefault("tests", [])
    data.setdefault("questions", [])
    data.setdefault("notes", [])
    if not data["subjects"]:
        seed = _book_seed_data()
        data["subjects"] = seed["subjects"]
        data["topics"] = seed["topics"]
        _book_save_raw(data)
    elif _book_dedupe_in_place(data):
        _book_save_raw(data)
    return data


def _book_save_raw(data):
    _book_ensure_dirs()
    tmp_path = BOOK_JSON_FILE + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp_path, BOOK_JSON_FILE)


def _book_decorate_images(raw_list):
    imgs = []
    for raw_img in (raw_list or []):
        if isinstance(raw_img, str):
            fn = _book_safe_filename(raw_img)
            if fn and os.path.exists(os.path.join(BOOK_IMAGES_DIR, fn)):
                imgs.append({"file": fn, "url": "file://" + os.path.join(BOOK_IMAGES_DIR, fn), "name": fn})
        elif isinstance(raw_img, dict):
            fn = _book_safe_filename(raw_img.get("file", ""))
            if fn and os.path.exists(os.path.join(BOOK_IMAGES_DIR, fn)):
                imgs.append({"file": fn, "url": "file://" + os.path.join(BOOK_IMAGES_DIR, fn), "name": str(raw_img.get("name", fn))})
    return imgs


def _book_decorate_folders(raw_folders):
    out = []
    for fld in (raw_folders or []):
        if not isinstance(fld, dict):
            continue
        item = dict(fld)
        item["images"] = _book_decorate_images(item.get("images", []))
        item["children"] = _book_decorate_folders(item.get("children", []))
        out.append(item)
    return out


def _book_collect_folder_image_files(raw_folders):
    files = []
    for fld in (raw_folders or []):
        if not isinstance(fld, dict):
            continue
        for raw_img in fld.get("images", []):
            fn = _book_safe_filename(raw_img if isinstance(raw_img, str) else raw_img.get("file", ""))
            if fn:
                files.append(fn)
        files.extend(_book_collect_folder_image_files(fld.get("children", [])))
    return files


def _book_decorate(data):
    out_q = []
    for q in data.get("questions", []):
        item = dict(q)
        fn = _book_safe_filename(item.get("imageFile", ""))
        orig_fn = _book_safe_filename(item.get("originalFile", "")) or fn
        item["imageUrl"] = ("file://" + os.path.join(BOOK_IMAGES_DIR, fn)) if fn and os.path.exists(os.path.join(BOOK_IMAGES_DIR, fn)) else ""
        item["originalUrl"] = ("file://" + os.path.join(BOOK_IMAGES_DIR, orig_fn)) if orig_fn and os.path.exists(os.path.join(BOOK_IMAGES_DIR, orig_fn)) else item["imageUrl"]
        item.setdefault("testId", "")
        item.setdefault("filterMode", "clean_marks")
        item.setdefault("cleanStrength", 65)
        item.setdefault("removeHighlighter", True)
        item.setdefault("fullWidth", False)
        out_q.append(item)
    out_n = []
    for n in data.get("notes", []):
        item = dict(n)
        item["images"] = _book_decorate_images(item.get("images", []))
        item["folders"] = _book_decorate_folders(item.get("folders", []))
        out_n.append(item)
    return {
        "ok": True,
        "storageDir": BOOK_DIR,
        "imagesDir": BOOK_IMAGES_DIR,
        "subjects": data.get("subjects", []),
        "topics": data.get("topics", []),
        "tests": data.get("tests", []),
        "questions": out_q,
        "notes": out_n,
    }


def _book_strip_file_url(path_or_url):
    s = str(path_or_url or "").strip()
    if s.startswith("file://"):
        s = urllib.parse.unquote(s[7:])
    return os.path.expanduser(s)


def _book_copy_image(src_path, prefix, cleanup_tmp=False):
    src = _book_strip_file_url(src_path)
    if not src or not os.path.isfile(src):
        return "", "Görsel dosyası bulunamadı"
    ext = os.path.splitext(src)[1].lower()
    if ext not in ALLOWED_IMAGE_EXTS:
        return "", "Desteklenmeyen görsel formatı (PNG/JPG/WEBP/SVG)"
    if os.path.getsize(src) > 25 * 1024 * 1024:
        return "", "Görsel 25 MB sınırını aşıyor"
    _book_ensure_dirs()
    fn = f"{_book_uid(prefix)}{ext}"
    dst = os.path.join(BOOK_IMAGES_DIR, fn)
    shutil.copy2(src, dst)
    if cleanup_tmp and os.path.basename(src).startswith("odak-book-"):
        try:
            os.remove(src)
        except Exception:
            pass
    return fn, ""


def _book_save_data_url_image(data_url, prefix):
    raw = str(data_url or "")
    m = re.match(r"^data:image/(png|jpe?g|webp|gif|bmp|svg\+xml);base64,(.+)$", raw, re.S | re.I)
    if not m:
        return ""
    fmt = m.group(1).lower()
    ext = ".jpg" if fmt == "jpeg" else (".svg" if fmt == "svg+xml" else f".{fmt}")
    try:
        blob = base64.b64decode(m.group(2))
    except Exception:
        return ""
    if not blob:
        return ""
    _book_ensure_dirs()
    fn = f"{_book_uid(prefix)}{ext}"
    with open(os.path.join(BOOK_IMAGES_DIR, fn), "wb") as f:
        f.write(blob)
    return fn


def _book_remove_image_file(fn):
    safe = _book_safe_filename(fn)
    if not safe:
        return
    p = os.path.join(BOOK_IMAGES_DIR, safe)
    if os.path.isfile(p):
        try:
            os.remove(p)
        except Exception:
            pass


def _book_capture_image(prefix):
    spectacle = shutil.which("spectacle")
    if not spectacle:
        return "", "KDE Spectacle bulunamadı"
    _book_ensure_dirs()
    fn = f"{_book_uid(prefix)}.png"
    out_path = os.path.join(BOOK_IMAGES_DIR, fn)
    try:
        res = subprocess.run(
            [spectacle, "-b", "-n", "-r", "-o", out_path],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=60,
            check=False,
        )
        if res.returncode == 0 and os.path.isfile(out_path) and os.path.getsize(out_path) > 0:
            return fn, ""
    except Exception:
        pass
    return "", "Ekran görüntüsü iptal edildi veya alınamadı"


def _book_new_question_record(subject_id, topic_id, test_id, filter_mode, orig_fn, proc_fn):
    now_ms = int(time.time() * 1000)
    return {
        "id": _book_uid("q"),
        "subjectId": str(subject_id or ""),
        "topicId": str(topic_id or ""),
        "testId": str(test_id or ""),
        "originalFile": orig_fn,
        "imageFile": proc_fn,
        "filterMode": str(filter_mode or "clean_marks"),
        "cleanStrength": 65,
        "removeHighlighter": True,
        "answer": "",
        "reason": "",
        "note": "",
        "starred": False,
        "fullWidth": False,
        "solved": False,
        "reviewCount": 0,
        "nextReviewAt": now_ms,
        "createdAt": now_ms,
        "updatedAt": now_ms,
    }


def cmd_book_load():
    return _book_decorate(_book_load_raw())


def cmd_book_capture_temp():
    spectacle = shutil.which("spectacle")
    if not spectacle:
        return {"ok": False, "error": "KDE Spectacle bulunamadı"}
    out_path = f"/tmp/odak-book-page-{int(time.time() * 1000)}.png"
    try:
        res = subprocess.run(
            [spectacle, "-b", "-n", "-r", "-o", out_path],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=60,
            check=False,
        )
        if res.returncode == 0 and os.path.isfile(out_path) and os.path.getsize(out_path) > 0:
            return {"ok": True, "url": "file://" + out_path, "path": out_path}
    except Exception:
        pass
    return {"ok": False, "error": "Ekran görüntüsü iptal edildi veya alınamadı"}


def cmd_book_add_question_file(subject_id, topic_id, src_path, test_id="", filter_mode="original"):
    fn, err = _book_copy_image(src_path, "q")
    if err:
        return {"ok": False, "error": err}
    data = _book_load_raw()
    q = _book_new_question_record(subject_id, topic_id, test_id, filter_mode, fn, fn)
    data["questions"].insert(0, q)
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedId"] = q["id"]
    return res


def cmd_book_add_question_spectacle(subject_id, topic_id, test_id="", filter_mode="original"):
    fn, err = _book_capture_image("q")
    if err:
        return {"ok": False, "error": err}
    data = _book_load_raw()
    q = _book_new_question_record(subject_id, topic_id, test_id, filter_mode, fn, fn)
    data["questions"].insert(0, q)
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedId"] = q["id"]
    return res


def cmd_book_add_question_processed(subject_id, topic_id, test_id, filter_mode, orig_path, proc_path):
    orig_fn, err1 = _book_copy_image(orig_path, "qo", cleanup_tmp=True)
    if err1:
        return {"ok": False, "error": err1}
    proc_path_s = str(proc_path or "").strip()
    if proc_path_s and _book_strip_file_url(proc_path_s) != _book_strip_file_url(orig_path):
        proc_fn, err2 = _book_copy_image(proc_path_s, "qp", cleanup_tmp=True)
        if err2:
            proc_fn = orig_fn
    else:
        proc_fn = orig_fn
    data = _book_load_raw()
    q = _book_new_question_record(subject_id, topic_id, test_id, filter_mode, orig_fn, proc_fn)
    data["questions"].insert(0, q)
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedId"] = q["id"]
    return res


def cmd_book_update_question_images(qid, filter_mode, clean_strength, remove_highlighter, orig_path, proc_path):
    target = str(qid or "")
    data = _book_load_raw()
    q_obj = None
    for q in data["questions"]:
        if str(q.get("id", "")) == target:
            q_obj = q
            break
    if q_obj is None:
        return {"ok": False, "error": "Soru bulunamadı"}

    old_orig = _book_safe_filename(q_obj.get("originalFile", ""))
    old_proc = _book_safe_filename(q_obj.get("imageFile", ""))

    new_orig = old_orig
    if orig_path and str(orig_path).strip() not in ("", "-", "keep"):
        fn, err = _book_copy_image(orig_path, "qo", cleanup_tmp=True)
        if err:
            return {"ok": False, "error": err}
        new_orig = fn

    new_proc = new_orig or old_proc
    if proc_path and str(proc_path).strip() not in ("", "-", "keep"):
        fn2, err2 = _book_copy_image(proc_path, "qp", cleanup_tmp=True)
        if err2:
            return {"ok": False, "error": err2}
        new_proc = fn2

    q_obj["originalFile"] = new_orig
    q_obj["imageFile"] = new_proc
    q_obj["filterMode"] = str(filter_mode or q_obj.get("filterMode", "clean_marks"))
    try:
        q_obj["cleanStrength"] = max(0, min(100, int(clean_strength)))
    except Exception:
        pass
    q_obj["removeHighlighter"] = str(remove_highlighter).lower() not in ("0", "false", "no")
    q_obj["updatedAt"] = int(time.time() * 1000)

    _book_save_raw(data)

    # Clean up replaced image files if no longer referenced
    for old_fn in {old_orig, old_proc}:
        if old_fn and old_fn not in (new_orig, new_proc):
            _book_remove_image_file(old_fn)

    return _book_decorate(data)


def cmd_book_rotate_question(qid):
    target = str(qid or "")
    conv = shutil.which("convert") or shutil.which("magick")
    if not conv:
        return {"ok": False, "error": "ImageMagick (convert) bulunamadı"}
    data = _book_load_raw()
    q_obj = None
    for q in data["questions"]:
        if str(q.get("id", "")) == target:
            q_obj = q
            break
    if q_obj is None:
        return {"ok": False, "error": "Soru bulunamadı"}

    old_orig = _book_safe_filename(q_obj.get("originalFile", ""))
    old_proc = _book_safe_filename(q_obj.get("imageFile", ""))
    src_orig = os.path.join(BOOK_IMAGES_DIR, old_orig) if old_orig else ""
    src_proc = os.path.join(BOOK_IMAGES_DIR, old_proc) if old_proc else ""

    new_orig = ""
    new_proc = ""
    if src_orig and os.path.isfile(src_orig):
        ext = os.path.splitext(old_orig)[1].lower()
        if ext != ".svg":
            new_orig = f"{_book_uid('qo')}{ext}"
            rc, _ = run_cmd([conv, src_orig, "-rotate", "90", os.path.join(BOOK_IMAGES_DIR, new_orig)], timeout=12.0)
            if rc != 0:
                new_orig = ""
    if src_proc and os.path.isfile(src_proc):
        if src_proc == src_orig and new_orig:
            new_proc = new_orig
        else:
            ext = os.path.splitext(old_proc)[1].lower()
            if ext != ".svg":
                new_proc = f"{_book_uid('qp')}{ext}"
                rc, _ = run_cmd([conv, src_proc, "-rotate", "90", os.path.join(BOOK_IMAGES_DIR, new_proc)], timeout=12.0)
                if rc != 0:
                    new_proc = ""

    if not new_proc and not new_orig:
        return {"ok": False, "error": "Görsel döndürülemedi"}

    q_obj["originalFile"] = new_orig or old_orig
    q_obj["imageFile"] = new_proc or old_proc
    q_obj["updatedAt"] = int(time.time() * 1000)
    _book_save_raw(data)

    for old_fn in {old_orig, old_proc}:
        if old_fn and old_fn not in (q_obj["originalFile"], q_obj["imageFile"]):
            _book_remove_image_file(old_fn)

    return _book_decorate(data)


def cmd_book_update_question(patch_json):
    try:
        patch = json.loads(patch_json)
    except Exception:
        return {"ok": False, "error": "Geçersiz veri"}
    qid = str(patch.get("id", ""))
    if not qid:
        return {"ok": False, "error": "Soru ID eksik"}
    data = _book_load_raw()
    allowed = (
        "subjectId", "topicId", "testId", "answer", "reason", "note",
        "starred", "fullWidth", "solved", "reviewCount", "nextReviewAt",
        "filterMode", "cleanStrength", "removeHighlighter",
    )
    found = False
    for q in data["questions"]:
        if str(q.get("id", "")) == qid:
            for k in allowed:
                if k in patch:
                    q[k] = patch[k]
            q["updatedAt"] = int(time.time() * 1000)
            found = True
            break
    if not found:
        return {"ok": False, "error": "Soru bulunamadı"}
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_delete_question(qid):
    target = str(qid or "")
    data = _book_load_raw()
    kept = []
    for q in data["questions"]:
        if str(q.get("id", "")) == target:
            _book_remove_image_file(q.get("imageFile", ""))
            _book_remove_image_file(q.get("originalFile", ""))
        else:
            kept.append(q)
    data["questions"] = kept
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_load_demos():
    data = _book_load_raw()
    _book_ensure_dirs()
    sub_by_name = {str(s.get("name", "")): s for s in data["subjects"]}
    top_by_key = {(str(t.get("subjectId", "")), str(t.get("name", ""))): t for t in data["topics"]}

    demos = [
        {
            "sub": "TYT Matematik", "top": "Temel Kavramlar", "ans": "C",
            "reason": "İşlem Hatası", "star": True, "wide": False,
            "note": "3a+2b+c=42 için b=2, c=1 verilirse 3a=39 -> a=13 bulunur.",
            "lines": [
                "a, b ve c pozitif tam sayılardır.",
                "3a + 2b + c = 42 olduğuna göre,",
                "a en fazla kaçtır?",
                "",
                "A) 11   B) 12   C) 13   D) 14   E) 15",
            ],
        },
        {
            "sub": "TYT Matematik", "top": "Temel Kavramlar", "ans": "A",
            "reason": "Konu Eksiği", "star": False, "wide": False,
            "note": "x<0, y>0 ve |y|>|x| çıkar. x+2y pozitif, y-x pozitif olur.",
            "lines": [
                "x ve y gerçel sayıları için:",
                "• x · y < 0   • x + y > 0   • x - y < 0",
                "koşulları sağlanmaktadır.",
                "Hangisi kesinlikle negatiftir?",
                "",
                "A) x+2y   B) y-x   C) x²·y   D) x/y   E) y²-x²",
            ],
        },
        {
            "sub": "TYT Matematik", "top": "Temel Kavramlar", "ans": "C",
            "reason": "", "star": False, "wide": False,
            "note": "Ortanca sayı = 115 / 5 = 23. En küçük + en büyük = 2 × 23 = 46.",
            "lines": [
                "Ardışık 5 tek sayının toplamı 115 ise",
                "en küçük ile en büyük sayının toplamı kaçtır?",
                "",
                "A) 42   B) 44   C) 46   D) 48   E) 50",
            ],
        },
        {
            "sub": "TYT Matematik", "top": "Temel Kavramlar", "ans": "B",
            "reason": "Dikkat Dağınıklığı", "star": True, "wide": False,
            "note": "9(A-B)=45 -> A-B=5. (9,4), (8,3), (7,2), (6,1) -> 4 tane!",
            "lines": [
                "İki basamaklı AB ve BA sayılarının farkı",
                "45 olduğuna göre kaç farklı AB vardır?",
                "(A ≠ 0, B ≠ 0)",
                "",
                "A) 3    B) 4    C) 5    D) 6    E) 7",
            ],
        },
        {
            "sub": "TYT Matematik", "top": "Sayı Problemleri", "ans": "A",
            "reason": "Yorum / Yeni Nesil", "star": True, "wide": True,
            "note": "Tam genişlik (tek sütun) örnek sorusu: 3s+5 = 4(s-2) -> s=13 -> 44 öğrenci.",
            "lines": [
                "Bir sınıftaki öğrenciler sıralara 3'erli oturursa 5 kişi ayakta kalıyor.",
                "4'erli otururlarsa 2 sıra tamamen boş kalıyor.",
                "Buna göre bu sınıfta toplam kaç öğrenci vardır?",
                "",
                "A) 44      B) 47      C) 50      D) 53      E) 56",
            ],
        },
        {
            "sub": "TYT Geometri", "top": "Özel Üçgenler", "ans": "C",
            "reason": "Konu Eksiği", "star": False, "wide": False,
            "note": "Taban açıları 70°-70°, açıortay 35° böler, dış açıdan 70+35=105°.",
            "lines": [
                "ABC ikizkenar üçgen (|AB| = |AC|)",
                "m(BAC) = 40° ve [BD] açıortay ise",
                "m(BDC) kaç derecedir?",
                "",
                "A) 75°  B) 95°  C) 105°  D) 110°  E) 115°",
            ],
        },
    ]

    now_ms = int(time.time() * 1000)
    added = 0
    for idx, d in enumerate(demos):
        sub = sub_by_name.get(d["sub"])
        if not sub:
            sub = {"id": _book_slug("s", d["sub"]), "name": d["sub"], "color": "#2563eb", "updatedAt": now_ms}
            data["subjects"].append(sub)
            sub_by_name[d["sub"]] = sub
        top = top_by_key.get((str(sub["id"]), d["top"]))
        if not top:
            top = {"id": _book_slug("t", f"{sub['id']}_{d['top']}"), "subjectId": sub["id"], "name": d["top"], "updatedAt": now_ms}
            data["topics"].append(top)
            top_by_key[(str(sub["id"]), d["top"])] = top

        w = 960 if d["wide"] else 620
        h = 38 + len(d["lines"]) * 38 + 24
        tspans = []
        y = 54
        for ln in d["lines"]:
            tspans.append(f"<text x='28' y='{y}' font-family='sans-serif' font-size='21' font-weight='500' fill='#0f172a'>{html_lib.escape(ln)}</text>")
            y += 38
        svg = (
            f"<svg xmlns='http://www.w3.org/2000/svg' width='{w}' height='{h}' viewBox='0 0 {w} {h}'>"
            f"<rect x='0' y='0' width='{w}' height='{h}' fill='#ffffff'/>"
            f"<rect x='4' y='4' width='{w - 8}' height='{h - 8}' rx='8' fill='none' stroke='#e2e8f0' stroke-width='2'/>"
            + "".join(tspans)
            + "</svg>"
        )
        fn = f"{_book_uid('qdemo')}_{idx}.svg"
        with open(os.path.join(BOOK_IMAGES_DIR, fn), "w", encoding="utf-8") as f:
            f.write(svg)

        q = _book_new_question_record(sub["id"], top["id"], "", "clean_marks", fn, fn)
        q["answer"] = d["ans"]
        q["reason"] = d["reason"]
        q["note"] = d["note"]
        q["starred"] = d["star"]
        q["fullWidth"] = d["wide"]
        data["questions"].insert(0, q)
        added += 1

    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedCount"] = added
    return res


def _book_find_or_create_note(data, tid):
    for n in data["notes"]:
        if str(n.get("topicId", "")) == tid:
            n.setdefault("images", [])
            n.setdefault("folders", [])
            return n
    sub_id = ""
    for t in data.get("topics", []):
        if str(t.get("id", "")) == tid:
            sub_id = str(t.get("subjectId", ""))
            break
    now_ms = int(time.time() * 1000)
    n = {"id": f"note_{tid}", "topicId": tid, "subjectId": sub_id, "content": "", "images": [], "folders": [], "updatedAt": now_ms}
    data["notes"].append(n)
    return n


def _book_strip_folder_for_save(fld):
    imgs = []
    for im in fld.get("images", []):
        if isinstance(im, str):
            sf = _book_safe_filename(im)
            if sf:
                imgs.append(sf)
        elif isinstance(im, dict):
            sf = _book_safe_filename(im.get("file", ""))
            if sf:
                imgs.append({"file": sf, "name": str(im.get("name", sf))})
    return {
        "id": str(fld.get("id") or _book_uid("fld")),
        "name": str(fld.get("name", "Klasör")),
        "content": str(fld.get("content", "")),
        "images": imgs,
        "children": [_book_strip_folder_for_save(c) for c in (fld.get("children") or []) if isinstance(c, dict)],
        "createdAt": int(fld.get("createdAt", time.time() * 1000) or 0),
        "updatedAt": int(fld.get("updatedAt", time.time() * 1000) or 0),
    }


def _book_find_folder(folders, folder_id):
    for f in folders:
        if str(f.get("id", "")) == folder_id:
            return f
        sub = _book_find_folder(f.get("children", []), folder_id)
        if sub is not None:
            return sub
    return None


def _book_remove_folder(folders, folder_id):
    kept = []
    removed_imgs = []
    for f in folders:
        if str(f.get("id", "")) == folder_id:
            removed_imgs.extend(_book_collect_folder_image_files([f]))
        else:
            sub_kept, sub_imgs = _book_remove_folder(f.get("children", []), folder_id)
            f["children"] = sub_kept
            removed_imgs.extend(sub_imgs)
            kept.append(f)
    return kept, removed_imgs


def cmd_book_save_note(topic_id, payload_or_text):
    tid = str(topic_id or "").strip()
    if not tid:
        return {"ok": False, "error": "Konu seçilmedi"}
    data = _book_load_raw()
    now_ms = int(time.time() * 1000)
    note = _book_find_or_create_note(data, tid)

    parsed = None
    raw_s = str(payload_or_text or "")
    if raw_s.startswith("{"):
        try:
            obj = json.loads(raw_s)
            if isinstance(obj, dict) and ("content" in obj or "folders" in obj):
                parsed = obj
        except Exception:
            parsed = None

    if parsed is not None:
        if "content" in parsed:
            note["content"] = str(parsed.get("content", ""))
        if "folders" in parsed and isinstance(parsed["folders"], list):
            note["folders"] = [_book_strip_folder_for_save(f) for f in parsed["folders"] if isinstance(f, dict)]
    else:
        note["content"] = raw_s
    note["updatedAt"] = now_ms
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_note_image(topic_id, source):
    tid = str(topic_id or "").strip()
    if not tid:
        return {"ok": False, "error": "Önce bir konu seç"}
    if source == "spectacle":
        fn, err = _book_capture_image("n")
    else:
        fn, err = _book_copy_image(source, "n")
    if err:
        return {"ok": False, "error": err}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    imgs = list(note.get("images", []))
    imgs.append(fn)
    note["images"] = imgs
    note["updatedAt"] = int(time.time() * 1000)
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_delete_note_image(topic_id, filename):
    tid = str(topic_id or "").strip()
    safe = _book_safe_filename(filename)
    if not tid or not safe:
        return {"ok": False, "error": "Geçersiz görsel"}
    data = _book_load_raw()
    for n in data["notes"]:
        if str(n.get("topicId", "")) == tid:
            imgs = []
            for raw_img in n.get("images", []):
                cur_fn = raw_img if isinstance(raw_img, str) else (raw_img.get("file", "") if isinstance(raw_img, dict) else "")
                if _book_safe_filename(cur_fn) == safe:
                    _book_remove_image_file(safe)
                else:
                    imgs.append(raw_img)
            n["images"] = imgs
            n["updatedAt"] = int(time.time() * 1000)
            break
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_folder(topic_id, parent_folder_id, name):
    tid = str(topic_id or "").strip()
    clean = str(name or "").strip()[:64]
    if not tid or not clean:
        return {"ok": False, "error": "Konu ve klasör adı gerekli"}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    now_ms = int(time.time() * 1000)
    fld = {
        "id": _book_uid("fld"),
        "name": clean,
        "content": "",
        "images": [],
        "children": [],
        "createdAt": now_ms,
        "updatedAt": now_ms,
    }
    pid = str(parent_folder_id or "").strip()
    if pid:
        parent = _book_find_folder(note["folders"], pid)
        if parent is None:
            return {"ok": False, "error": "Üst klasör bulunamadı"}
        parent.setdefault("children", []).append(fld)
    else:
        note["folders"].append(fld)
    note["updatedAt"] = now_ms
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedFolderId"] = fld["id"]
    return res


def cmd_book_rename_folder(topic_id, folder_id, name):
    tid = str(topic_id or "").strip()
    fid = str(folder_id or "").strip()
    clean = str(name or "").strip()[:64]
    if not tid or not fid or not clean:
        return {"ok": False, "error": "Geçersiz klasör adı"}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    fld = _book_find_folder(note["folders"], fid)
    if fld is None:
        return {"ok": False, "error": "Klasör bulunamadı"}
    now_ms = int(time.time() * 1000)
    fld["name"] = clean
    fld["updatedAt"] = now_ms
    note["updatedAt"] = now_ms
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_delete_folder(topic_id, folder_id):
    tid = str(topic_id or "").strip()
    fid = str(folder_id or "").strip()
    if not tid or not fid:
        return {"ok": False, "error": "Geçersiz klasör"}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    kept, removed_imgs = _book_remove_folder(note["folders"], fid)
    note["folders"] = kept
    for fn in removed_imgs:
        _book_remove_image_file(fn)
    note["updatedAt"] = int(time.time() * 1000)
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_folder_image(topic_id, folder_id, source):
    tid = str(topic_id or "").strip()
    fid = str(folder_id or "").strip()
    if not tid or not fid:
        return {"ok": False, "error": "Klasör seçilmedi"}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    fld = _book_find_folder(note["folders"], fid)
    if fld is None:
        return {"ok": False, "error": "Klasör bulunamadı"}
    if source == "spectacle":
        fn, err = _book_capture_image("nf")
    else:
        fn, err = _book_copy_image(source, "nf")
    if err:
        return {"ok": False, "error": err}
    now_ms = int(time.time() * 1000)
    fld.setdefault("images", []).append(fn)
    fld["updatedAt"] = now_ms
    note["updatedAt"] = now_ms
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_delete_folder_image(topic_id, folder_id, filename):
    tid = str(topic_id or "").strip()
    fid = str(folder_id or "").strip()
    safe = _book_safe_filename(filename)
    if not tid or not fid or not safe:
        return {"ok": False, "error": "Geçersiz görsel"}
    data = _book_load_raw()
    note = _book_find_or_create_note(data, tid)
    fld = _book_find_folder(note["folders"], fid)
    if fld is None:
        return {"ok": False, "error": "Klasör bulunamadı"}
    imgs = []
    for raw_img in fld.get("images", []):
        cur_fn = raw_img if isinstance(raw_img, str) else (raw_img.get("file", "") if isinstance(raw_img, dict) else "")
        if _book_safe_filename(cur_fn) == safe:
            _book_remove_image_file(safe)
        else:
            imgs.append(raw_img)
    fld["images"] = imgs
    fld["updatedAt"] = int(time.time() * 1000)
    note["updatedAt"] = fld["updatedAt"]
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_subject(name, color="#38bdf8"):
    clean = str(name or "").strip()[:48]
    if not clean:
        return {"ok": False, "error": "Ders adı boş olamaz"}
    col = str(color or "#38bdf8").strip()
    if not re.match(r"^#[0-9A-Fa-f]{6}$", col):
        col = "#38bdf8"
    data = _book_load_raw()
    for s in data["subjects"]:
        if str(s.get("name", "")).strip().lower() == clean.lower():
            return {"ok": False, "error": "Bu ders zaten mevcut"}
    sid = _book_slug("s", clean)
    now_ms = int(time.time() * 1000)
    data["subjects"].append({
        "id": sid,
        "name": clean,
        "color": col,
        "updatedAt": now_ms,
    })
    # Also create default 'Genel' topic matching repo behavior
    data["topics"].append({
        "id": _book_slug("t", f"{sid}_genel"),
        "subjectId": sid,
        "name": "Genel",
        "updatedAt": now_ms,
    })
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_delete_subject(sid):
    target = str(sid or "")
    data = _book_load_raw()
    data["subjects"] = [s for s in data["subjects"] if str(s.get("id", "")) != target]
    removed_tids = {str(t.get("id", "")) for t in data["topics"] if str(t.get("subjectId", "")) == target}
    data["topics"] = [t for t in data["topics"] if str(t.get("subjectId", "")) != target]
    data["tests"] = [t for t in data.get("tests", []) if str(t.get("topicId", "")) not in removed_tids]
    kept_q = []
    for q in data["questions"]:
        if str(q.get("subjectId", "")) == target or str(q.get("topicId", "")) in removed_tids:
            _book_remove_image_file(q.get("imageFile", ""))
            _book_remove_image_file(q.get("originalFile", ""))
        else:
            kept_q.append(q)
    data["questions"] = kept_q
    kept_n = []
    for n in data["notes"]:
        if str(n.get("topicId", "")) in removed_tids:
            for raw_img in n.get("images", []):
                _book_remove_image_file(raw_img if isinstance(raw_img, str) else (raw_img.get("file", "") if isinstance(raw_img, dict) else ""))
            for fn in _book_collect_folder_image_files(n.get("folders", [])):
                _book_remove_image_file(fn)
        else:
            kept_n.append(n)
    data["notes"] = kept_n
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_topic(subject_id, name):
    sid = str(subject_id or "").strip()
    clean = str(name or "").strip()[:64]
    if not sid or not clean:
        return {"ok": False, "error": "Ders ve konu adı gerekli"}
    data = _book_load_raw()
    for t in data["topics"]:
        if str(t.get("subjectId", "")) == sid and str(t.get("name", "")).strip().lower() == clean.lower():
            return {"ok": False, "error": "Bu konu zaten mevcut"}
    tid = _book_slug("t", f"{sid}_{clean}")
    data["topics"].append({
        "id": tid,
        "subjectId": sid,
        "name": clean,
        "updatedAt": int(time.time() * 1000),
    })
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedTopicId"] = tid
    return res


def cmd_book_delete_topic(tid):
    target = str(tid or "")
    data = _book_load_raw()
    data["topics"] = [t for t in data["topics"] if str(t.get("id", "")) != target]
    data["tests"] = [t for t in data.get("tests", []) if str(t.get("topicId", "")) != target]
    kept_q = []
    for q in data["questions"]:
        if str(q.get("topicId", "")) == target:
            _book_remove_image_file(q.get("imageFile", ""))
            _book_remove_image_file(q.get("originalFile", ""))
        else:
            kept_q.append(q)
    data["questions"] = kept_q
    kept_n = []
    for n in data["notes"]:
        if str(n.get("topicId", "")) == target:
            for raw_img in n.get("images", []):
                _book_remove_image_file(raw_img if isinstance(raw_img, str) else (raw_img.get("file", "") if isinstance(raw_img, dict) else ""))
            for fn in _book_collect_folder_image_files(n.get("folders", [])):
                _book_remove_image_file(fn)
        else:
            kept_n.append(n)
    data["notes"] = kept_n
    _book_save_raw(data)
    return _book_decorate(data)


def cmd_book_add_test(topic_id, name):
    tid = str(topic_id or "").strip()
    clean = str(name or "").strip()[:64]
    if not tid or not clean:
        return {"ok": False, "error": "Konu ve test adı gerekli"}
    data = _book_load_raw()
    for t in data.get("tests", []):
        if str(t.get("topicId", "")) == tid and str(t.get("name", "")).strip().lower() == clean.lower():
            return {"ok": False, "error": "Bu test zaten mevcut"}
    now_ms = int(time.time() * 1000)
    test_id = _book_uid("tst")
    data["tests"].append({
        "id": test_id,
        "topicId": tid,
        "name": clean,
        "createdAt": now_ms,
        "updatedAt": now_ms,
    })
    _book_save_raw(data)
    res = _book_decorate(data)
    res["addedTestId"] = test_id
    return res


def cmd_book_delete_test(test_id):
    target = str(test_id or "")
    data = _book_load_raw()
    data["tests"] = [t for t in data.get("tests", []) if str(t.get("id", "")) != target]
    for q in data["questions"]:
        if str(q.get("testId", "")) == target:
            q["testId"] = ""
    _book_save_raw(data)
    return _book_decorate(data)


def _book_import_img_list(raw_imgs, prefix):
    out = []
    for im in (raw_imgs or []):
        if isinstance(im, str):
            if im.startswith("data:image/"):
                saved = _book_save_data_url_image(im, prefix)
                if saved:
                    out.append(saved)
            else:
                sf = _book_safe_filename(im)
                if sf and os.path.exists(os.path.join(BOOK_IMAGES_DIR, sf)):
                    out.append(sf)
        elif isinstance(im, dict):
            raw_url = im.get("dataUrl") or im.get("url") or ""
            nm = str(im.get("name", "")).strip()
            if raw_url.startswith("data:image/"):
                saved = _book_save_data_url_image(raw_url, prefix)
                if saved:
                    out.append({"file": saved, "name": nm or saved} if nm else saved)
            else:
                sf = _book_safe_filename(im.get("file", ""))
                if sf and os.path.exists(os.path.join(BOOK_IMAGES_DIR, sf)):
                    out.append({"file": sf, "name": nm or sf} if nm else sf)
    return out


def _book_import_folders(raw_folders):
    out = []
    for fld in (raw_folders or []):
        if not isinstance(fld, dict) or not fld.get("name"):
            continue
        now_ms = int(time.time() * 1000)
        out.append({
            "id": str(fld.get("id") or _book_uid("fld")),
            "name": str(fld.get("name", "Klasör")),
            "content": str(fld.get("content", "")),
            "images": _book_import_img_list(fld.get("images", []), "nf"),
            "children": _book_import_folders(fld.get("children", [])),
            "createdAt": int(fld.get("createdAt", now_ms) or now_ms),
            "updatedAt": int(fld.get("updatedAt", now_ms) or now_ms),
        })
    return out


def cmd_book_import_json(src_path):
    p = _book_strip_file_url(src_path)
    if not p or not os.path.isfile(p):
        return {"ok": False, "error": "Yedek dosyası bulunamadı"}
    try:
        with open(p, "r", encoding="utf-8") as f:
            incoming = json.load(f)
    except Exception:
        return {"ok": False, "error": "JSON dosyası okunamadı"}
    if not isinstance(incoming, dict):
        return {"ok": False, "error": "Geçersiz yedek formatı"}

    data = _book_load_raw()
    sub_ids = {str(s.get("id", "")) for s in data["subjects"]}
    top_ids = {str(t.get("id", "")) for t in data["topics"]}
    test_ids = {str(t.get("id", "")) for t in data.get("tests", [])}
    q_ids = {str(q.get("id", "")) for q in data["questions"]}
    note_by_tid = {str(n.get("topicId", "")): n for n in data["notes"]}

    imp_q = 0
    imp_n = 0
    for s in incoming.get("subjects", []):
        if isinstance(s, dict) and s.get("id") and s.get("name") and str(s["id"]) not in sub_ids:
            data["subjects"].append({
                "id": str(s["id"]),
                "name": str(s["name"]),
                "color": str(s.get("color", "#38bdf8")),
                "updatedAt": int(s.get("updatedAt", time.time() * 1000) or 0),
            })
            sub_ids.add(str(s["id"]))

    for t in incoming.get("topics", []):
        if isinstance(t, dict) and t.get("id") and t.get("name") and str(t["id"]) not in top_ids:
            data["topics"].append({
                "id": str(t["id"]),
                "subjectId": str(t.get("subjectId", "")),
                "name": str(t["name"]),
                "updatedAt": int(t.get("updatedAt", time.time() * 1000) or 0),
            })
            top_ids.add(str(t["id"]))

    for tst in incoming.get("tests", []):
        if isinstance(tst, dict) and tst.get("id") and tst.get("name") and str(tst["id"]) not in test_ids:
            now_ms = int(time.time() * 1000)
            data["tests"].append({
                "id": str(tst["id"]),
                "topicId": str(tst.get("topicId", "")),
                "name": str(tst["name"]),
                "createdAt": int(tst.get("createdAt", now_ms) or now_ms),
                "updatedAt": int(tst.get("updatedAt", now_ms) or now_ms),
            })
            test_ids.add(str(tst["id"]))

    for q in incoming.get("questions", []):
        if not isinstance(q, dict) or not q.get("id") or str(q["id"]) in q_ids:
            continue
        fn = _book_safe_filename(q.get("imageFile", ""))
        if not fn or not os.path.exists(os.path.join(BOOK_IMAGES_DIR, fn)):
            src_data = q.get("processedDataUrl") or q.get("originalDataUrl") or q.get("imageDataUrl") or ""
            fn = _book_save_data_url_image(src_data, "q") if src_data else ""
        if not fn:
            continue
        orig_fn = _book_safe_filename(q.get("originalFile", ""))
        if (not orig_fn or not os.path.exists(os.path.join(BOOK_IMAGES_DIR, orig_fn))):
            orig_data = q.get("originalDataUrl") or ""
            if orig_data and orig_data != q.get("processedDataUrl"):
                orig_fn = _book_save_data_url_image(orig_data, "qo") or fn
            else:
                orig_fn = fn
        now_ms = int(time.time() * 1000)
        data["questions"].insert(0, {
            "id": str(q["id"]),
            "subjectId": str(q.get("subjectId", "")),
            "topicId": str(q.get("topicId", "")),
            "testId": str(q.get("testId", "")),
            "originalFile": orig_fn,
            "imageFile": fn,
            "filterMode": str(q.get("filterMode", "clean_marks")),
            "cleanStrength": int(q.get("cleanStrength", 65) or 65),
            "removeHighlighter": bool(q.get("removeHighlighter", True)),
            "answer": str(q.get("answer", "")),
            "reason": str(q.get("reason", "")),
            "note": str(q.get("note", "")),
            "starred": bool(q.get("starred", False)),
            "fullWidth": bool(q.get("fullWidth", False)),
            "solved": bool(q.get("solved", False)),
            "reviewCount": int(q.get("reviewCount", 0) or 0),
            "nextReviewAt": int(q.get("nextReviewAt", now_ms) or now_ms),
            "createdAt": int(q.get("createdAt", now_ms) or now_ms),
            "updatedAt": int(q.get("updatedAt", now_ms) or now_ms),
        })
        q_ids.add(str(q["id"]))
        imp_q += 1

    for n in incoming.get("notes", []):
        if not isinstance(n, dict) or not n.get("topicId"):
            continue
        tid = str(n["topicId"])
        img_files = _book_import_img_list(n.get("images", []), "n")
        imp_folders = _book_import_folders(n.get("folders", []))
        if tid in note_by_tid:
            existing = note_by_tid[tid]
            if not str(existing.get("content", "")).strip() and str(n.get("content", "")).strip():
                existing["content"] = str(n.get("content", ""))
            cur_imgs = list(existing.get("images", []))
            for item in img_files:
                if item not in cur_imgs:
                    cur_imgs.append(item)
            existing["images"] = cur_imgs
            cur_flds = list(existing.get("folders", []))
            cur_fids = {str(f.get("id", "")) for f in cur_flds}
            for f_item in imp_folders:
                if str(f_item.get("id", "")) not in cur_fids:
                    cur_flds.append(f_item)
            existing["folders"] = cur_flds
        else:
            note_obj = {
                "id": str(n.get("id", f"note_{tid}")),
                "topicId": tid,
                "subjectId": str(n.get("subjectId", "")),
                "content": str(n.get("content", "")),
                "images": img_files,
                "folders": imp_folders,
                "updatedAt": int(n.get("updatedAt", time.time() * 1000) or 0),
            }
            data["notes"].append(note_obj)
            note_by_tid[tid] = note_obj
        imp_n += 1

    _book_dedupe_in_place(data)
    _book_save_raw(data)
    res = _book_decorate(data)
    res["importedQuestions"] = imp_q
    res["importedNotes"] = imp_n
    return res


def _book_file_to_data_url(fn):
    safe = _book_safe_filename(fn)
    fp = os.path.join(BOOK_IMAGES_DIR, safe) if safe else ""
    if not fp or not os.path.isfile(fp):
        return ""
    ext = os.path.splitext(safe)[1].lower().lstrip(".")
    mime = "jpeg" if ext in ("jpg", "jpeg") else ("svg+xml" if ext == "svg" else ext)
    with open(fp, "rb") as f:
        return f"data:image/{mime};base64," + base64.b64encode(f.read()).decode("ascii")


def _book_export_images(raw_imgs):
    out = []
    for raw_img in (raw_imgs or []):
        fn = _book_safe_filename(raw_img if isinstance(raw_img, str) else raw_img.get("file", ""))
        durl = _book_file_to_data_url(fn)
        if durl:
            nm = str(raw_img.get("name", fn)) if isinstance(raw_img, dict) else fn
            out.append({"file": fn, "name": nm, "dataUrl": durl})
    return out


def _book_export_folders(raw_folders):
    out = []
    for fld in (raw_folders or []):
        if not isinstance(fld, dict):
            continue
        item = dict(fld)
        item["images"] = _book_export_images(item.get("images", []))
        item["children"] = _book_export_folders(item.get("children", []))
        out.append(item)
    return out


def cmd_book_export_json():
    data = _book_load_raw()
    ts = time.strftime("%Y-%m-%d_%H%M%S")
    fname = f"odak-kitap-yedek-{ts}.json"
    out_dir = BOOK_EXPORTS_DIR
    for cand in ("~/Belgeler", "~/Documents"):
        d = os.path.expanduser(cand)
        if os.path.isdir(d):
            out_dir = d
            break
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, fname)

    exp_q = []
    for q in data.get("questions", []):
        item = dict(q)
        p_url = _book_file_to_data_url(item.get("imageFile", ""))
        o_url = _book_file_to_data_url(item.get("originalFile", ""))
        if p_url:
            item["processedDataUrl"] = p_url
        if o_url:
            item["originalDataUrl"] = o_url
        elif p_url:
            item["originalDataUrl"] = p_url
        exp_q.append(item)

    exp_n = []
    for n in data.get("notes", []):
        item = dict(n)
        item["images"] = _book_export_images(item.get("images", []))
        item["folders"] = _book_export_folders(item.get("folders", []))
        exp_n.append(item)

    payload = {
        "version": 4,
        "exportedAt": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "subjects": data.get("subjects", []),
        "topics": data.get("topics", []),
        "tests": data.get("tests", []),
        "questions": exp_q,
        "notes": exp_n,
    }
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False)
    return {"ok": True, "path": out_path}


def _book_render_folders_html(folders, depth=0):
    chunks = []
    for fld in (folders or []):
        body = html_lib.escape(str(fld.get("content", ""))).replace("\n", "<br>")
        imgs_html = ""
        for raw_img in fld.get("images", []):
            fn = _book_safe_filename(raw_img if isinstance(raw_img, str) else raw_img.get("file", ""))
            fp = os.path.join(BOOK_IMAGES_DIR, fn) if fn else ""
            if fp and os.path.isfile(fp):
                imgs_html += f"<div class='nimg-card'><img src='file://{html_lib.escape(fp)}'></div>"
        img_grid = f"<div class='nimg-grid'>{imgs_html}</div>" if imgs_html else ""
        sub_html = _book_render_folders_html(fld.get("children", []), depth + 1)
        pad = min(depth, 4) * 14
        chunks.append(
            f"<div class='folder' style='margin-left:{pad}px'>"
            f"<div class='folder-title'>▸ {html_lib.escape(str(fld.get('name', '')))}</div>"
            + (f"<div class='body'>{body}</div>" if body else "")
            + img_grid
            + sub_html
            + "</div>"
        )
    return "".join(chunks)


def cmd_book_export_pdf(mode="questions", opts_json=""):
    data = _book_load_raw()
    mode = "notes" if mode == "notes" else "questions"
    opts = {}
    if opts_json:
        try:
            parsed = json.loads(opts_json)
            if isinstance(parsed, dict):
                opts = parsed
        except Exception:
            pass

    scope = str(opts.get("scope", "all"))
    test_filter = str(opts.get("testId", ""))
    flt_mode = str(opts.get("filterMode", "all"))
    spacing_mm = max(0, min(80, int(opts.get("spacingMm", 20) or 20)))
    grid_style = str(opts.get("gridStyle", "dots"))
    pdf_theme = "dark" if str(opts.get("theme", "light")) == "dark" else "light"
    include_cover = opts.get("includeCover", True) is not False
    include_ak = opts.get("includeAnswerKey", True) is not False
    new_page_per_topic = opts.get("newPagePerTopic", False) is True
    show_divider = opts.get("showDivider", True) is not False
    exclude_solved = opts.get("excludeSolved", False) is True
    open_after = opts.get("openAfter", False) is True

    sub_map = {str(s["id"]): s for s in data.get("subjects", [])}
    top_map = {str(t["id"]): t for t in data.get("topics", [])}
    test_map = {str(t["id"]): t for t in data.get("tests", [])}
    now_ms = int(time.time() * 1000)
    ts = time.strftime("%Y-%m-%d_%H%M%S")
    _book_ensure_dirs()

    is_dark = (pdf_theme == "dark")
    bg_col = "#0f172a" if is_dark else "#ffffff"
    fg_col = "#e2e8f0" if is_dark else "#0f172a"
    muted_col = "#94a3b8" if is_dark else "#64748b"
    border_col = "#334155" if is_dark else "#d4d4d8"
    card_bg = "#1e293b" if is_dark else "#ffffff"

    if grid_style == "dots":
        dot_c = "#475569" if is_dark else "#cbd5e1"
        sol_bg = f"background-image:radial-gradient({dot_c} 0.9px, transparent 0.9px);background-size:14px 14px;"
    elif grid_style == "grid":
        line_c = "#2d3a4e" if is_dark else "#e6ecf5"
        sol_bg = f"background-image:linear-gradient(to right,{line_c} 1px,transparent 1px),linear-gradient(to bottom,{line_c} 1px,transparent 1px);background-size:14px 14px;"
    elif grid_style == "lined":
        line_c = "#334155" if is_dark else "#e2e8f0"
        sol_bg = f"background-image:repeating-linear-gradient(to bottom,transparent,transparent 20px,{line_c} 21px);"
    else:
        sol_bg = ""

    body_parts = []
    toc_parts = []

    if mode == "questions":
        pool = []
        for q in data.get("questions", []):
            sid = str(q.get("subjectId", ""))
            tid = str(q.get("topicId", ""))
            if scope.startswith("sub:") and scope[4:] != sid:
                continue
            if scope.startswith("top:") and scope[4:] != tid:
                continue
            if test_filter and str(q.get("testId", "")) != test_filter:
                continue
            if exclude_solved and q.get("solved"):
                continue
            if flt_mode == "due" and (q.get("solved") or int(q.get("nextReviewAt", 0) or 0) > now_ms):
                continue
            if flt_mode == "star" and not q.get("starred"):
                continue
            fn = _book_safe_filename(q.get("imageFile", ""))
            fp = os.path.join(BOOK_IMAGES_DIR, fn) if fn else ""
            if fp and os.path.isfile(fp):
                pool.append((q, fp))
        if not pool:
            return {"ok": False, "error": "Seçilen filtreye uygun soru yok"}

        # Group by (subjectId, topicId, testId)
        groups = []
        grouped_map = {}
        for q, fp in pool:
            key = (str(q.get("subjectId", "")), str(q.get("topicId", "")), str(q.get("testId", "")))
            if key not in grouped_map:
                grouped_map[key] = []
                groups.append(key)
            grouped_map[key].append((q, fp))

        ak_sections = []
        for g_idx, key in enumerate(groups):
            sid, tid, tstid = key
            s_obj = sub_map.get(sid, {})
            t_obj = top_map.get(tid, {})
            tst_obj = test_map.get(tstid, {})
            s_name = html_lib.escape(str(s_obj.get("name", "Genel")))
            s_col = html_lib.escape(str(s_obj.get("color", "#2563eb")))
            t_name = html_lib.escape(str(t_obj.get("name", "Konu")))
            tst_name = html_lib.escape(str(tst_obj.get("name", "")))
            header_lbl = f"{s_name} • {t_name}" + (f" • {tst_name}" if tst_name else "")
            items = grouped_map[key]

            toc_parts.append(f"<div class='toc-row'><span>{header_lbl}</span><span>{len(items)} soru</span></div>")
            brk_cls = " group-break" if (new_page_per_topic and g_idx > 0) else ""
            cards_html = []
            ak_rows = []
            for idx, (q, fp) in enumerate(items, start=1):
                wide_cls = " wide" if q.get("fullWidth") else ""
                star_txt = " ★" if q.get("starred") else ""
                img_cls = "q-img dark-invert" if (is_dark and q.get("filterMode") in ("clean_marks", "bw")) else "q-img"
                sol_box = f"<div class='sol-space' style='height:{spacing_mm}mm;{sol_bg}'></div>" if spacing_mm > 0 else ""
                cards_html.append(
                    f"<div class='q-card{wide_cls}'>"
                    f"<div class='q-num'>{idx}. Soru{star_txt}</div>"
                    f"<img class='{img_cls}' src='file://{html_lib.escape(fp)}'>"
                    f"{sol_box}"
                    f"</div>"
                )
                ans = html_lib.escape(str(q.get("answer", "") or "—"))
                rsn = html_lib.escape(str(q.get("reason", "")))
                nt = html_lib.escape(str(q.get("note", ""))).replace("\n", " ")
                ak_rows.append(
                    f"<div class='ak-item'><b>{idx}. Soru:</b> Cevap [<b>{ans}</b>]"
                    + (f" <span class='muted'>({rsn})</span>" if rsn else "")
                    + (f"<div class='ak-note'>{nt}</div>" if nt else "")
                    + "</div>"
                )

            div_cls = " q-grid divider" if show_divider else " q-grid"
            body_parts.append(
                f"<section class='topic-sec{brk_cls}'>"
                f"<div class='banner' style='background:{s_col}'>{header_lbl}</div>"
                f"<div class='{div_cls.strip()}'>{''.join(cards_html)}</div>"
                f"</section>"
            )
            ak_sections.append(f"<div class='ak-sec'><div class='banner' style='background:{s_col}'>{header_lbl}</div>{''.join(ak_rows)}</div>")

        if include_cover:
            today_str = time.strftime("%d.%m.%Y")
            cover_html = (
                f"<section class='cover'>"
                f"<div class='cover-hero'><h1>YANLIŞ SORULAR KİTABI</h1>"
                f"<p>{len(pool)} Soru · {len(groups)} Bölüm · {today_str}</p></div>"
                f"<h2>İÇİNDEKİLER</h2><div class='toc'>{''.join(toc_parts)}</div>"
                f"</section>"
            )
        else:
            cover_html = ""
        ak_html = (
            f"<section class='ak-page'><h2>CEVAP ANAHTARI VE ÇÖZÜM İPUÇLARI</h2>{''.join(ak_sections)}</section>"
            if include_ak else ""
        )
        title = "Yanlış Sorular Kitabım"
        content_html = cover_html + "".join(body_parts) + ak_html
    else:
        non_empty = []
        for n in data.get("notes", []):
            tid = str(n.get("topicId", ""))
            t_obj = top_map.get(tid, {})
            sid = str(t_obj.get("subjectId", n.get("subjectId", "")))
            if scope.startswith("sub:") and scope[4:] != sid:
                continue
            if scope.startswith("top:") and scope[4:] != tid:
                continue
            if str(n.get("content", "")).strip() or n.get("images") or n.get("folders"):
                non_empty.append((n, t_obj, sub_map.get(sid, {})))
        if not non_empty:
            return {"ok": False, "error": "Dışa aktarılacak ders notu yok"}

        for n, t_obj, s_obj in non_empty:
            s_name = html_lib.escape(str(s_obj.get("name", "Genel")))
            s_col = html_lib.escape(str(s_obj.get("color", "#2563eb")))
            t_name = html_lib.escape(str(t_obj.get("name", "Not")))
            toc_parts.append(f"<div class='toc-row'><span>{s_name} / {t_name}</span><span>Not</span></div>")
            body = html_lib.escape(str(n.get("content", ""))).replace("\n", "<br>")
            imgs_html = ""
            for raw_img in n.get("images", []):
                fn = _book_safe_filename(raw_img if isinstance(raw_img, str) else raw_img.get("file", ""))
                fp = os.path.join(BOOK_IMAGES_DIR, fn) if fn else ""
                if fp and os.path.isfile(fp):
                    imgs_html += f"<div class='nimg-card'><img src='file://{html_lib.escape(fp)}'></div>"
            img_grid = f"<div class='nimg-grid'>{imgs_html}</div>" if imgs_html else ""
            folders_html = _book_render_folders_html(n.get("folders", []))
            body_parts.append(
                f"<section class='note-card'>"
                f"<div class='banner' style='background:{s_col}'>{s_name} / {t_name}</div>"
                + (f"<div class='body'>{body}</div>" if body else "")
                + img_grid
                + folders_html
                + "</section>"
            )

        cover_html = (
            f"<section class='cover'>"
            f"<div class='cover-hero'><h1>DERS NOTLARIM</h1>"
            f"<p>{len(non_empty)} Konu Notu · {time.strftime('%d.%m.%Y')}</p></div>"
            f"<h2>İÇİNDEKİLER</h2><div class='toc'>{''.join(toc_parts)}</div></section>"
        ) if include_cover else ""
        title = "Ders Notlarım"
        content_html = cover_html + "".join(body_parts)

    html_doc = (
        f"<!doctype html><html lang='tr'><head><meta charset='utf-8'><title>{title}</title>"
        "<style>"
        "@page{size:A4;margin:12mm}"
        f"body{{font-family:system-ui,-apple-system,sans-serif;background:{bg_col};color:{fg_col};max-width:920px;margin:0 auto;padding:14px}}"
        ".cover{page-break-after:always;padding-bottom:16px}"
        ".cover-hero{background:#0f172a;color:#f8fafc;padding:24px;border-radius:12px;margin-bottom:18px;border:1px solid #334155}"
        ".cover-hero h1{margin:0 0 6px;font-size:24px}.cover-hero p{margin:0;color:#cbd5e1;font-size:13px}"
        f"h2{{font-size:14px;border-bottom:1px solid {border_col};padding-bottom:6px;margin:14px 0 10px}}"
        ".toc{display:flex;flex-direction:column;gap:6px}"
        f".toc-row{{display:flex;justify-content:space-between;font-size:12.5px;padding:4px 0;border-bottom:1px dashed {border_col}}}"
        ".topic-sec{margin-bottom:16px}.group-break{page-break-before:always}"
        ".banner{color:#fff;font-size:11.5px;font-weight:700;padding:6px 10px;border-radius:6px;margin-bottom:10px}"
        ".q-grid{display:grid;grid-template-columns:1fr 1fr;gap:12px;align-items:start;position:relative}"
        f".q-grid.divider{{column-gap:16px}}"
        f".q-card{{background:{card_bg};border:1px solid {border_col};border-radius:8px;padding:8px;break-inside:avoid}}"
        ".q-card.wide{grid-column:1 / -1}"
        ".q-num{font-size:11px;font-weight:700;margin-bottom:5px}"
        ".q-img{width:100%;max-height:360px;object-fit:contain;display:block;border-radius:4px;background:#fff}"
        ".q-img.dark-invert{filter:invert(0.92) hue-rotate(180deg)}"
        f".sol-space{{margin-top:6px;border-top:1px dashed {border_col};border-radius:4px}}"
        ".ak-page{page-break-before:always}.ak-sec{margin-bottom:14px}"
        f".ak-item{{font-size:12px;padding:5px 0;border-bottom:1px dashed {border_col}}}"
        f".ak-note{{font-size:11.5px;color:{muted_col};margin-top:2px}}.muted{{color:{muted_col}}}"
        f".note-card{{background:{card_bg};border:1px solid {border_col};border-radius:10px;padding:12px;margin-bottom:14px;break-inside:avoid}}"
        ".body{font-size:13px;line-height:1.55;margin-bottom:8px}"
        ".nimg-grid{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:8px 0}"
        f".nimg-card{{border:1px solid {border_col};border-radius:6px;padding:4px;background:#fff}}"
        ".nimg-card img{width:100%;max-height:260px;object-fit:contain;display:block}"
        f".folder{{border-left:2px solid {border_col};padding-left:10px;margin-top:10px}}"
        ".folder-title{font-size:13px;font-weight:700;margin-bottom:4px}"
        "</style></head><body>"
        f"{content_html}</body></html>"
    )
    html_path = os.path.join(BOOK_EXPORTS_DIR, f"odak-{mode}-{ts}.html")
    pdf_path = os.path.join(BOOK_EXPORTS_DIR, f"odak-{mode}-{ts}.pdf")
    with open(html_path, "w", encoding="utf-8") as f:
        f.write(html_doc)

    out_path = html_path
    out_fmt = "html"
    if shutil.which("weasyprint"):
        rc, _ = run_cmd(["weasyprint", html_path, pdf_path], timeout=35.0)
        if rc == 0 and os.path.isfile(pdf_path):
            out_path, out_fmt = pdf_path, "pdf"
    if out_fmt == "html" and shutil.which("wkhtmltopdf"):
        rc, _ = run_cmd(["wkhtmltopdf", "--enable-local-file-access", html_path, pdf_path], timeout=35.0)
        if rc == 0 and os.path.isfile(pdf_path):
            out_path, out_fmt = pdf_path, "pdf"
    if out_fmt == "html":
        for browser in ("chromium", "chromium-browser", "google-chrome", "google-chrome-stable", "brave"):
            b_bin = shutil.which(browser)
            if b_bin:
                rc, _ = run_cmd([b_bin, "--headless", "--disable-gpu", f"--print-to-pdf={pdf_path}", f"file://{html_path}"], timeout=35.0)
                if rc == 0 and os.path.isfile(pdf_path):
                    out_path, out_fmt = pdf_path, "pdf"
                    break

    if open_after:
        opener = shutil.which("xdg-open")
        if opener:
            try:
                subprocess.Popen([opener, out_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            except Exception:
                pass

    return {"ok": True, "path": out_path, "format": out_fmt}


def cmd_book_open_dir():
    _book_ensure_dirs()
    opener = shutil.which("xdg-open") or shutil.which("dolphin")
    if not opener:
        return {"ok": False, "error": "Dosya yöneticisi bulunamadı"}
    try:
        subprocess.Popen([opener, BOOK_DIR], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "path": BOOK_DIR}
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
    elif c == "qalc-plot" and len(argv) >= 2:
        xmn = argv[2] if len(argv) >= 3 else "-10"
        xmx = argv[3] if len(argv) >= 4 else "10"
        smp = argv[4] if len(argv) >= 5 else "65"
        out = cmd_qalc_plot(argv[1], xmn, xmx, smp)
    elif c == "qalc-bases" and len(argv) >= 2:
        out = cmd_qalc_bases(argv[1])
    elif c == "powernet":
        out = cmd_powernet()
    elif c == "powernet-profile" and len(argv) >= 2:
        out = cmd_powernet_profile(argv[1])
    elif c == "bt-toggle" and len(argv) >= 3:
        out = cmd_bt_toggle(argv[1], argv[2])
    elif c == "clipboard":
        out = cmd_clipboard()
    elif c == "clipboard-set" and len(argv) >= 2:
        out = cmd_clipboard_set(argv[1])
    elif c == "dnd" and len(argv) >= 2:
        out = cmd_dnd(argv[1])
    elif c == "notify" and len(argv) >= 3:
        snd = argv[3] if len(argv) >= 4 else "0"
        out = cmd_notify(argv[1], argv[2], sound=snd)
    elif c == "ambient-state":
        out = cmd_ambient_state()
    elif c == "ambient-set" and len(argv) >= 2:
        out = cmd_ambient_set(argv[1])
    elif c == "capture-screen":
        out = cmd_capture_screen()
    elif c == "export-report" and len(argv) >= 3:
        out = cmd_export_report(argv[1], argv[2])
    elif c == "compact-step" and len(argv) >= 3:
        out = cmd_compact_step(argv[1], argv[2])
    elif c == "launch" and len(argv) >= 2:
        out = cmd_launch(argv[1])
    elif c == "deck-launch" and len(argv) >= 2:
        out = cmd_deck_launch(argv[1])
    elif c == "audio-toggle-default":
        out = cmd_audio_toggle_default()
    elif c == "lock-screen":
        out = cmd_lock_screen()
    elif c == "book-load":
        out = cmd_book_load()
    elif c == "book-capture-temp":
        out = cmd_book_capture_temp()
    elif c == "book-add-question-file" and len(argv) >= 4:
        tst = argv[4] if len(argv) >= 5 else ""
        flt = argv[5] if len(argv) >= 6 else "original"
        out = cmd_book_add_question_file(argv[1], argv[2], argv[3], tst, flt)
    elif c == "book-add-question-spectacle" and len(argv) >= 3:
        tst = argv[3] if len(argv) >= 4 else ""
        flt = argv[4] if len(argv) >= 5 else "original"
        out = cmd_book_add_question_spectacle(argv[1], argv[2], tst, flt)
    elif c == "book-add-question-processed" and len(argv) >= 7:
        out = cmd_book_add_question_processed(argv[1], argv[2], argv[3], argv[4], argv[5], argv[6])
    elif c == "book-update-question-images" and len(argv) >= 7:
        out = cmd_book_update_question_images(argv[1], argv[2], argv[3], argv[4], argv[5], argv[6])
    elif c == "book-rotate-question" and len(argv) >= 2:
        out = cmd_book_rotate_question(argv[1])
    elif c == "book-update-question" and len(argv) >= 2:
        out = cmd_book_update_question(argv[1])
    elif c == "book-delete-question" and len(argv) >= 2:
        out = cmd_book_delete_question(argv[1])
    elif c == "book-load-demos":
        out = cmd_book_load_demos()
    elif c == "book-save-note" and len(argv) >= 3:
        out = cmd_book_save_note(argv[1], argv[2])
    elif c == "book-add-note-image" and len(argv) >= 3:
        out = cmd_book_add_note_image(argv[1], argv[2])
    elif c == "book-delete-note-image" and len(argv) >= 3:
        out = cmd_book_delete_note_image(argv[1], argv[2])
    elif c == "book-add-folder" and len(argv) >= 4:
        out = cmd_book_add_folder(argv[1], argv[2], argv[3])
    elif c == "book-rename-folder" and len(argv) >= 4:
        out = cmd_book_rename_folder(argv[1], argv[2], argv[3])
    elif c == "book-delete-folder" and len(argv) >= 3:
        out = cmd_book_delete_folder(argv[1], argv[2])
    elif c == "book-add-folder-image" and len(argv) >= 4:
        out = cmd_book_add_folder_image(argv[1], argv[2], argv[3])
    elif c == "book-delete-folder-image" and len(argv) >= 4:
        out = cmd_book_delete_folder_image(argv[1], argv[2], argv[3])
    elif c == "book-add-subject" and len(argv) >= 2:
        col = argv[2] if len(argv) >= 3 else "#38bdf8"
        out = cmd_book_add_subject(argv[1], col)
    elif c == "book-delete-subject" and len(argv) >= 2:
        out = cmd_book_delete_subject(argv[1])
    elif c == "book-add-topic" and len(argv) >= 3:
        out = cmd_book_add_topic(argv[1], argv[2])
    elif c == "book-delete-topic" and len(argv) >= 2:
        out = cmd_book_delete_topic(argv[1])
    elif c == "book-add-test" and len(argv) >= 3:
        out = cmd_book_add_test(argv[1], argv[2])
    elif c == "book-delete-test" and len(argv) >= 2:
        out = cmd_book_delete_test(argv[1])
    elif c == "book-import-json" and len(argv) >= 2:
        out = cmd_book_import_json(argv[1])
    elif c == "book-export-json":
        out = cmd_book_export_json()
    elif c == "book-export-pdf":
        m = argv[1] if len(argv) >= 2 else "questions"
        oj = argv[2] if len(argv) >= 3 else ""
        out = cmd_book_export_pdf(m, oj)
    elif c == "book-open-dir":
        out = cmd_book_open_dir()
    else:
        out = {"ok": False, "error": "unknown command"}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
