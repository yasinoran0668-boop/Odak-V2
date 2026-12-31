#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLUGIN_ID="org.odak.hud"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  echo "Hata: kpackagetool6 bulunamadı. KDE Plasma 6 (CachyOS) üzerinde çalıştığından emin ol." >&2
  exit 1
fi

if kpackagetool6 --type Plasma/Applet --show "$PLUGIN_ID" >/dev/null 2>&1; then
  echo "Mevcut Odak HUD widget'ı güncelleniyor..."
  kpackagetool6 --type Plasma/Applet --upgrade "$SCRIPT_DIR"
else
  echo "Odak HUD widget'ı kuruluyor..."
  kpackagetool6 --type Plasma/Applet --install "$SCRIPT_DIR"
fi

echo ""
echo "Tamamlandı!"
echo "• Masaüstüne eklemek için: Sağ tık → Masaüstünü Düzenle → Araç Ekle → 'Odak HUD'"
echo "• Değişikliklerin hemen görünmesi için gerekirse: plasmashell --replace &"
