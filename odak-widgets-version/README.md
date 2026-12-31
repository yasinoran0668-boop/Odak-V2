# Odak HUD — KDE Plasma 6 Widget (v2.1.0)

CachyOS / KDE Plasma 6 için geliştirilen **Odak HUD**, web sürümündeki neredeyse tüm araçları yerel Qt 6 / QML performansıyla masaüstüne taşır.

## Özellikler (v2.1.0)

- **Geri Sayım** — Flip (`D-DIN Condensed Bold`) ve sade rakam seçenekleri, ilerleme çubuğu, **Çoklu Hedefler** ekleme/silme
- **Saat** — Büyük Flip saat, tarih/hafta/yılın günü, UTC saat dilimi ve alternatif `12H/24H` gösterimi
- **Kronometre** — Salise hassasiyeti, tur kayıtları ve çift tıklamalı sıfırlama koruması
- **Odak & Pomodoro** — Serbest/Pomodoro modu, ders seçimi ve satır içi `+ Ders ekle`, set göstergesi ve **Zen Modu** (`ESC` ile kapanır)
- **Takvim** — Pazartesi başlangıçlı aylık ızgara, Türkiye resmi/dini tatilleri (2026–2027 Diyanet), özel günler ve tek seferlik / yıllık özel etkinlikler
- **Notlar** — 6 renk etiketi, arama, sabitleme (pin) ve **Arşiv / Geri Al**
- **Pano (Mini Widget'lar)**
  - Bugün Özeti
  - Günlük Niyet & Öncelikler (günlük otomatik yenileme)
  - Soru Sayacı (`-1 / +1 / +5 / +10 / +20`)
  - Canlı Hava Durumu (`Open-Meteo`, 6 saat önbellek)
  - Canlı Ezan Vakitleri (`Aladhan / Diyanet`, sıradaki vakte kalan süre)
  - Güvenli Hesap Makinesi (`MathEval.js`, `eval()` içermez)
  - Konu Takibi & Aralıklı Tekrar (`1-3-7-14-30 gün`)
  - Çoklu Hedefler Özeti
- **İlerleme** — Günlük/Haftalık/Çözülen Soru/Seri KPI kartları, son 7 gün grafiği, ders dağılımı, **Haftalık Rapor** ve **Deneme Net Takibi**
- **Hızlı Düğmeler** — Başlık çubuğundan tek tıkla `ZEN`, `KİTAP`, `WEB` ve Ayarlar (`⚙`)

> **Not:** Google ile bulut oturum açma, Yanlış Sorular Kitabı editörü ve YouTube/Spotify gömülü oynatıcıları hafif Plasma 6 eklentisinde `QtWebEngine` yerine üst çubuktaki **KİTAP** ve **WEB** düğmeleriyle tarayıcıda açılır.

## Kurulum ve Güncelleme (CachyOS / fish)

İlk kurulum:
```fish
git clone https://github.com/yasinoran0668-boop/Odak-V2.git
cd Odak-V2/odak-widgets-version
chmod +x install.sh
./install.sh
```

Hızlı güncelleme kısayolu (`odak-guncelle`):
```fish
alias --save odak-guncelle 'git -C ~/Odak-V2 pull && ~/Odak-V2/odak-widgets-version/install.sh && systemctl --user restart plasma-plasmashell'
```
Sonrasında sadece:
```fish
odak-guncelle
```
yazarak en güncel sürümü kurabilirsiniz.
