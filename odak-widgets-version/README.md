# Odak HUD — KDE Plasma 6 Widget (v2.2.0)

CachyOS / KDE Plasma 6 için geliştirilen **Odak HUD**, web sürümündeki araçları yerel Qt 6 / QML performansıyla masaüstüne taşır.

## Özellikler (v2.2.0)

- **Geri Sayım** — Flip (`D-DIN Condensed Bold`) ve sade rakam seçenekleri, isteğe bağlı **Salise** sütunu, ilerleme çubuğu ve **Çoklu Hedefler** ekleme/silme
- **Saat** — Büyük Flip saat, tarih/hafta/yılın günü, UTC saat dilimi ve alternatif `12H/24H` gösterimi
- **Kronometre** — Salise hassasiyeti, tur kayıtları ve çift tıklamalı sıfırlama koruması
- **Odak & Pomodoro** — Serbest/Pomodoro modu, ders seçimi ve satır içi `+ Ders ekle`, set göstergesi, Pomodoro bitiş **Toast bildirimi** ve **Zen Modu** (`Z` / `ESC`)
- **Takvim** — Pazartesi başlangıçlı aylık ızgara, Türkiye resmi/dini tatilleri (2026–2027 Diyanet), özel günler ve tek seferlik / yıllık özel etkinlikler
- **Notlar** — 6 renk etiketi, arama, sabitleme (pin), **Arşiv / Geri Al** ve güvenli **Markdown Önizle / Düzenle** modu
- **16 Widget'lı Pano** — Hazır profiller (incl. *Hava & Ezan*), özel **+ Profil kaydet / sil**, widget ekle/gizle, sırala (`←/→`), yükseklik (`K/O/U`), genişlik (`1/2 ↔ Tam`) ve sıfırla:
  1. Saat
  2. Geri Sayım
  3. Bugün Özeti (`GoalRing` dairesel hedef halkası ile)
  4. Odak / Pomodoro Mini
  5. Mini Takvim
  6. Bugünkü Görevler
  7. Mini Kronometre
  8. Haftalık İlerleme
  9. Canlı Hava Durumu (`Open-Meteo`, 6 saat önbellek, geniş görünüm)
  10. Canlı Ezan Vakitleri (`Aladhan / Diyanet`, sıradaki vakte kalan süre & 5 dk kala uyarı)
  11. Güvenli Hesap Makinesi (`MathEval.js`, geçmişli, `eval()` içermez)
  12. Çoklu Hedefler Özeti
  13. Günlük Niyet & Öncelikler (günlük otomatik yenileme)
  14. Konu Takibi & Aralıklı Tekrar (`1-3-7-14-30 gün`, tek tıkla Takvime ekle)
  15. Soru Sayacı (`-1 / +1 / +5 / +10 / +20`)
  16. Ortam / Müzik Başlatıcı (Web / YouTube / Spotify kısayolları)
- **İlerleme** — **`GoalRing` dairesel hedef halkalı** Günlük KPI kartı, Haftalık/Çözülen Soru/Seri kartları, son 7 gün grafiği, ders dağılımı, **Haftalık Rapor** ve **Deneme Net Takibi**
- **500+ Seçkin Söz Kütüphanesi** — `Uyarlanabilir`, `Stoacı`, `Üretken`, `Kozmik`, `Yoğunluk` ve tüm Türkçe arşiv kategorileri + özelleştirilebilir yenileme aralığı
- **Atmosferik Işıklandırma & Menü Konumu** — Günün saatine göre hafif arka plan tonu; sekmeleri `Üst`, `Alt`, `Sol` veya `Sağ` kenara taşıma
- **Klavye Kısayolları** — `1–8` sekmeler, `Z` Zen modu, `Space` odak başlat/duraklat, `?` kısayol rehberi, `Esc` kapat
- **JSON Yedekleme** — Ayarlar → **Yedekleme (JSON)** sayfasından tüm notlar, hedefler, netler, etkinlikler, konular, kayıtlar, dersler ve pano düzeni/profilleri dışa veya içe aktarılabilir
- **Yerel HTML Kitap Seçici** — Ayarlar → Genel üzerinden masaüstündeki `.html` dosyası seçilip başlık çubuğundaki `KİTAP` düğmesiyle açılabilir
- **Hızlı Düğmeler** — Başlık çubuğundan tek tıkla `ZEN`, `KİTAP`, `WEB`, `?` ve Ayarlar (`⚙`)

> **Platform Notu:** Hafif Plasma 6 eklentisinde `QtWebEngine` ve tarayıcı OAuth oturumu bulunmadığından **Google Auth / Bulut Senkronu**, **Yanlış Sorular Kitabı editörü** ve gömülü **WebAudio Ortam Sesleri / YouTube / Spotify oynatıcıları** yerel panelde doğrudan çalıştırılmak yerine `KİTAP`, `WEB` ve Ortam başlatıcı düğmeleriyle tarayıcıda açılır.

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
