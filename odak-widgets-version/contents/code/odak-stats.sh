#!/bin/sh
# Odak HUD ultra-fast POSIX System Monitor collector (~10ms, zero Python startup).
# Caches sysfs hwmon/cpufreq/drm paths for 60s in /tmp/odak-hud-paths.env.

PREV="/tmp/odak-hud-fast-prev"
CACHE="/tmp/odak-hud-paths.env"
NOW_MS=$(date +%s%3N 2>/dev/null || echo "$(date +%s)000")
NOW_S=$(date +%s)

discover_paths() {
  CPU_TEMP=""
  CPU_TEMP_FB=""
  GPU_TEMP=""
  for hdir in /sys/class/hwmon/hwmon*; do
    [ -r "$hdir/name" ] || continue
    hname=$(cat "$hdir/name" 2>/dev/null | tr 'A-Z' 'a-z')
    for tp in "$hdir"/temp*_input; do
      [ -r "$tp" ] || continue
      lblp="${tp%_input}_label"
      lbl=""
      [ -r "$lblp" ] && lbl=$(cat "$lblp" 2>/dev/null | tr 'A-Z' 'a-z')
      case "$hname" in
        k10temp|zenpower|coretemp|cpu_thermal|acpitz)
          case "$lbl" in
            *tctl*|*package*|*tdie*) CPU_TEMP="$tp" ;;
            *) [ -z "$CPU_TEMP" ] && CPU_TEMP="$tp" ;;
          esac
          ;;
        amdgpu|nvidia|nouveau|i915|xe)
          case "$lbl" in
            *edge*|*junction*) [ -z "$GPU_TEMP" ] && GPU_TEMP="$tp" ;;
            *) [ -z "$GPU_TEMP" ] && GPU_TEMP="$tp" ;;
          esac
          ;;
        *)
          [ -z "$CPU_TEMP_FB" ] && CPU_TEMP_FB="$tp"
          ;;
      esac
    done
  done
  if [ -z "$CPU_TEMP" ]; then
    for tp in /sys/class/thermal/thermal_zone*/temp; do
      [ -r "$tp" ] && CPU_TEMP="$tp" && break
    done
  fi
  [ -z "$CPU_TEMP" ] && CPU_TEMP="$CPU_TEMP_FB"

  GPU_BUSY=""
  for bp in /sys/class/drm/card[0-9]*/device/gpu_busy_percent; do
    [ -r "$bp" ] && GPU_BUSY="$GPU_BUSY $bp"
  done
  GPU_SCLK=""
  for sp in /sys/class/drm/card[0-9]*/device/pp_dpm_sclk; do
    [ -r "$sp" ] && GPU_SCLK="$GPU_SCLK $sp"
  done
  GPU_IFREQ=""
  for ip in /sys/class/drm/card[0-9]*/gt_cur_freq_mhz; do
    [ -r "$ip" ] && GPU_IFREQ="$GPU_IFREQ $ip"
  done

  {
    printf 'CACHE_TS=%s\n' "$NOW_S"
    printf 'CPU_TEMP="%s"\n' "$CPU_TEMP"
    printf 'GPU_TEMP="%s"\n' "$GPU_TEMP"
    printf 'GPU_BUSY="%s"\n' "$GPU_BUSY"
    printf 'GPU_SCLK="%s"\n' "$GPU_SCLK"
    printf 'GPU_IFREQ="%s"\n' "$GPU_IFREQ"
  } > "$CACHE" 2>/dev/null
}

if [ -r "$CACHE" ]; then
  . "$CACHE"
  AGE=$((NOW_S - ${CACHE_TS:-0}))
  if [ "$AGE" -gt 60 ] || [ "$AGE" -lt 0 ]; then
    discover_paths
  fi
else
  discover_paths
fi

# 1. CPU stats (/proc/stat)
set -- $(head -n 1 /proc/stat 2>/dev/null)
shift # drop "cpu"
USER=${1:-0}; NICE=${2:-0}; SYS=${3:-0}; IDLE=${4:-0}; IOWAIT=${5:-0}
IRQ=${6:-0}; SIRQ=${7:-0}; STEAL=${8:-0}
CUR_IDLE=$((IDLE + IOWAIT))
CUR_TOTAL=$((USER + NICE + SYS + IDLE + IOWAIT + IRQ + SIRQ + STEAL))

# 2. Net totals (/proc/net/dev)
NET_OUT=$(awk 'NR>2 {
  iface=$1; sub(/:/,"",iface);
  if (iface!="lo" && iface !~ /^(docker|veth|virbr)/) {
    rx += $2; tx += $10;
  }
} END { printf "%.0f %.0f", rx+0, tx+0 }' /proc/net/dev 2>/dev/null)
CUR_RX=${NET_OUT%% *}
CUR_TX=${NET_OUT##* }

# Read previous counters
P_TS=0; P_IDLE=0; P_TOTAL=0; P_RX=0; P_TX=0
if [ -r "$PREV" ]; then
  read P_TS P_IDLE P_TOTAL P_RX P_TX < "$PREV" 2>/dev/null || true
fi
printf '%s %s %s %s %s\n' "$NOW_MS" "$CUR_IDLE" "$CUR_TOTAL" "$CUR_RX" "$CUR_TX" > "$PREV" 2>/dev/null

# Compute CPU%, DL B/s, UL B/s
CALC=$(awk -v ct="$CUR_TOTAL" -v ci="$CUR_IDLE" -v pt="${P_TOTAL:-0}" -v pi="${P_IDLE:-0}" \
  -v now="$NOW_MS" -v pts="${P_TS:-0}" -v crx="$CUR_RX" -v ctx="$CUR_TX" \
  -v prx="${P_RX:-0}" -v ptx="${P_TX:-0}" 'BEGIN {
  cpu=0;
  if (pt > 0 && ct > pt) {
    dt = ct - pt; di = ci - pi;
    cpu = (dt - di) / dt * 100.0;
    if (cpu < 0) cpu = 0;
    if (cpu > 100) cpu = 100;
  }
  dl=0; ul=0;
  if (pts > 0 && now > pts && crx >= prx) {
    ds = (now - pts) / 1000.0;
    if (ds < 0.15) ds = 0.15;
    dl = (crx - prx) / ds;
    ul = (ctx >= ptx) ? (ctx - ptx) / ds : 0;
  }
  printf "%.1f %.0f %.0f", cpu, dl, ul;
}')
set -- $CALC
CPU_PCT=${1:-0}; DL_BPS=${2:-0}; UL_BPS=${3:-0}

# 3. CPU freq (GHz)
CPU_GHZ=$(cat /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq 2>/dev/null | \
  awk '{ s+=$1; n++ } END { if (n>0) printf "%.2f", (s/n)/1000000.0; else printf "0" }')
if [ "$CPU_GHZ" = "0" ] || [ -z "$CPU_GHZ" ]; then
  CPU_GHZ=$(awk -F: '/^cpu MHz/ { s+=$2; n++ } END { if (n>0) printf "%.2f", (s/n)/1000.0; else printf "0.00" }' /proc/cpuinfo 2>/dev/null)
fi

# 4. Temps
CPU_T="0.0"
if [ -n "$CPU_TEMP" ] && [ -r "$CPU_TEMP" ]; then
  raw=$(cat "$CPU_TEMP" 2>/dev/null)
  CPU_T=$(awk -v r="${raw:-0}" 'BEGIN { if (r>0 && r<150000) printf "%.1f", r/1000.0; else printf "0.0" }')
fi
GPU_T="0.0"
if [ -n "$GPU_TEMP" ] && [ -r "$GPU_TEMP" ]; then
  raw=$(cat "$GPU_TEMP" 2>/dev/null)
  GPU_T=$(awk -v r="${raw:-0}" 'BEGIN { if (r>0 && r<150000) printf "%.1f", r/1000.0; else printf "0.0" }')
fi

# 5. GPU usage & freq (multi-card: pick highest active reading)
GPU_PCT="0.0"
for bp in $GPU_BUSY; do
  [ -r "$bp" ] || continue
  v=$(cat "$bp" 2>/dev/null)
  case "$v" in ''|*[!0-9]*) continue ;; esac
  if awk -v a="$v" -v b="$GPU_PCT" 'BEGIN { exit !(a > b) }'; then
    GPU_PCT=$(awk -v a="$v" 'BEGIN { printf "%.1f", a }')
  fi
done

GPU_MHZ="0"
for sp in $GPU_SCLK; do
  [ -r "$sp" ] || continue
  m=$(awk '/\*/ { for (i=1;i<=NF;i++) if ($i ~ /[0-9]+[Mm][Hh][Zz]/) { gsub(/[^0-9]/,"",$i); if ($i+0>mx) mx=$i+0 } } END { print mx+0 }' "$sp" 2>/dev/null)
  [ "${m:-0}" -gt "${GPU_MHZ:-0}" ] && GPU_MHZ="$m"
done
if [ "$GPU_MHZ" = "0" ]; then
  for ip in $GPU_IFREQ; do
    [ -r "$ip" ] || continue
    v=$(cat "$ip" 2>/dev/null)
    case "$v" in ''|*[!0-9]*) continue ;; esac
    [ "$v" -gt "$GPU_MHZ" ] && GPU_MHZ="$v"
  done
fi

# 6. Memory & Swap (/proc/meminfo)
MEM_OUT=$(awk '
  /^MemTotal:/     { mt=$2 }
  /^MemAvailable:/ { ma=$2 }
  /^MemFree:/      { mf=$2 }
  /^SwapTotal:/    { st=$2 }
  /^SwapFree:/     { sf=$2 }
  END {
    av = (ma > 0) ? ma : mf;
    mp = (mt > 0) ? (mt - av) / mt * 100.0 : 0;
    sp = (st > 0) ? (st - sf) / st * 100.0 : 0;
    printf "%.1f %.1f %.1f %.1f %.1f %.1f", mp, (mt-av)/1048576.0, mt/1048576.0, sp, (st-sf)/1048576.0, st/1048576.0;
  }
' /proc/meminfo 2>/dev/null)
set -- $MEM_OUT
MEM_PCT=${1:-0}; MEM_U=${2:-0}; MEM_T=${3:-0}
SWP_PCT=${4:-0}; SWP_U=${5:-0}; SWP_T=${6:-0}

# 7. Disk (/)
DISK_OUT=$(df -Pk / 2>/dev/null | awk 'NR==2 {
  t=$2+0; u=$3+0;
  p=(t>0)?u/t*100.0:0;
  printf "%.1f %.1f %.1f", p, u/1048576.0, t/1048576.0;
}')
set -- $DISK_OUT
DISK_PCT=${1:-0}; DISK_U=${2:-0}; DISK_T=${3:-0}

printf '{"ok":true,"cpuPct":%s,"cpuTemp":%s,"cpuFreqGhz":%s,"gpuPct":%s,"gpuTemp":%s,"gpuFreqMhz":%s,"memPct":%s,"memUsedGb":%s,"memTotalGb":%s,"swapPct":%s,"swapUsedGb":%s,"swapTotalGb":%s,"diskPct":%s,"diskUsedGb":%s,"diskTotalGb":%s,"dlBps":%s,"ulBps":%s,"dlTotalBytes":%s,"ulTotalBytes":%s}\n' \
  "$CPU_PCT" "$CPU_T" "$CPU_GHZ" "$GPU_PCT" "$GPU_T" "$GPU_MHZ" \
  "$MEM_PCT" "$MEM_U" "$MEM_T" "$SWP_PCT" "$SWP_U" "$SWP_T" \
  "$DISK_PCT" "$DISK_U" "$DISK_T" "$DL_BPS" "$UL_BPS" "$CUR_RX" "$CUR_TX"
