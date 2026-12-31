# Odak HUD — KDE Plasma 6 Widget (v2.5.0)

CachyOS / KDE Plasma 6 için geliştirilen **Odak HUD**, web sürümündeki araçları ve KDE Plasma 6 sistem widget'larını yerel performans ve **8 bölümlü tam ayarlar paneli** ile tek masaüstü panelinde birleştirir.

## Özellikler (v2.5.0)

- **8 Bölümlü Düzenli Ayarlar Paneli:**
  1. **Genel** — Kimlik & hedef, dil, 24 saat, motivasyon sözleri, Web URL & yerel HTML kitap seçici
  2. **Görünüm** — Tema, vurgu rengi, opaklık, genel yazı ölçeği, motivasyon sözü boyutu, rakam stili, menü konumu, atmosferik ışıklandırma
  3. **Pomodoro ve Hedefler** — Pomodoro süreleri, günlük/haftalık/soru/net hedefleri ve bildirimler
  4. **Konum (Hava & Ezan)** — Şehir, enlem/boylam ve hızlı şehirler
  5. **Sistem Monitörü** — Yenileme hızı (`0.5s`–`5s`), grafik veri noktası (`20–80`), sütun sayısı, ızgara/dolgu/ölçek çizgileri ve CPU/GPU/Bellek/Ağ/Disk sensör grubu filtreleri
  6. **Medya, Ses & Parlaklık** — MPRIS kapak/ek tuşlar, Ses yenileme/`%150` varsayılan/mikrofon/uygulamalar sekmesi, **3+ monitör `ddcutil`/PowerDevil parlaklık taraması**, parlaklık adımı, sessiz OSD, Gece Işığı & özel koyu/açık tema şemaları, KDE Connect ayarları
  7. **Pano & Araçlar** — Kartlar arası boşluk (`4–16px`), Hesap Makinesi geçmişi, Soru Sayacı hızlı tuşları, Geri Sayım salise/ilerleme çubuğu, Takvim resmi/özel günler, Notlar Markdown önizleme ve Hava Durumu yenileme aralığı
  8. **Yedekleme (JSON)** — Tüm ayar ve kayıtları dışa/içe aktar
- **Esnek & Sürükle-Bırak Pano (21 Widget)** — Web sürümü + KDE Plasma 6 sistem araçları:
  - **Sistem Monitörü (Hızlı):** Doğrudan POSIX `sh`/`awk` (`odak-stats.sh`) toplayıcısıyla gecikmesiz 4×3 canlı grafikler, seçilebilir yenileme hızı (`0.5s` / `1s` / `2s`), min/maks ölçek etiketleri ve `plasma-systemmonitor` kısayolu
  - **Ortam Denetleyicisi (MPRIS):** Kapak görseli, çalınan parça/sanatçı, Oynat/Duraklat, Önceki, Sonraki, Karıştır ve Tekrarla (`playerctl` / `qdbus6`)
  - **Ses Düzeyi:** **Aygıtlar** (aktif port adlarıyla net çıkış/mikrofon ayrımı) ve **Uygulamalar** sekmeleri, sessize alma ve **`Sesi sonuna kadar aç (%150)`** anahtarı (`pactl` / `wpctl`)
  - **Parlaklık ve Renk (Çoklu Monitör):** Plasma 6.2+ **`org.kde.ScreenBrightness`** (`qdbus6` + `busctl` `iu`/`uu`) ve **`ddcutil`** harici monitör taraması ile **tüm monitörleri ayrı ayrı** algılayıp kontrol etme, **Gece Işığı** aç/kapat + K sıcaklığı ve **Tema (Koyu Kip)** değiştirici
  - **KDE Connect:** Bağlı cihazlar, pil/şarj durumu, **Çaldır (Telefonumu Bul)** ve KDE Connect başlatıcı
  - **Geliştirilmiş Hesap Makinesi:** KDE düzeniyle uyumlu `C`, `÷`, `×`, `AC`, `⌫`, 2 satırlı `=`, geniş `0` ve `,` tuşları
  - **Yeni hazır profil:** **`Sistem`** profili ile tüm yeni KDE kartları ve hesap makinesi tek tıkla yerleşir (*Varsayılan*, *Kütüphane*, *Deneme Sınavı*, *Sabah Rutini*, *Hava & Ezan*, *Sistem*)
  - **Genişlik / Yükseklik / Sürükle-Bırak:** `1/4`–`Tam`, `1x`–`3x`, sağ/alt kenar + sağ alt `◢` tutamaç, `⋮⋮` sürükle-bırak ve `← → ↑ ↓` sıralama
  - **Diğer Kartlar:** Saat, Geri Sayım, Bugün (`GoalRing`), Odak/Pomodoro, Mini Takvim, Notlar, Kronometre, İlerleme, Hava Durumu, Ezan Vakitleri, Çoklu Hedefler, Günlük Niyet, Konu Takibi, Soru Sayacı ve Ortam/Medya web başlatıcı
- **Ayarlanabilir Motivasyon Sözü & Genel Yazı Boyutu** — Ayarlar → Görünüm → **Motivasyon Sözü Boyutu** (`12–32px`, varsayılan `16px`) ve **Yazı Boyutu Ölçeği** (`%85–%140`) ile tüm yazıları ölçekleyebilirsin
- **Geri Sayım** — Flip / sade rakam, isteğe bağlı **Salise** sütunu, ilerleme çubuğu ve **Çoklu Hedefler**
- **Saat** — Büyük Flip saat, tarih/hafta/yılın günü, UTC saat dilimi ve alternatif `12H/24H` gösterimi
- **Kronometre** — Salise hassasiyeti, tur kayıtları ve sıfırlama koruması
- **Odak & Pomodoro** — Serbest/Pomodoro modu, ders seçimi (`+ Ders ekle`), Pomodoro bitiş **Toast bildirimi** ve **Zen Modu** (`Z` / `ESC`)
- **Takvim** — Pazartesi başlangıçlı aylık ızgara, Türkiye resmi/dini tatilleri (2026–2027 Diyanet), özel günler ve özel etkinlikler
- **Notlar** — Canlı pano senkronu, 6 renk etiketi, arama, sabitleme, **Arşiv / Geri Al** ve güvenli **Markdown Önizle / Düzenle**
- **İlerleme** — `GoalRing` dairesel hedef halkalı Günlük KPI kartı, son 7 gün grafiği, ders dağılımı, **Haftalık Rapor** ve **Deneme Net Takibi**
- **500+ Seçkin Söz Kütüphanesi** — `Uyarlanabilir`, `Stoacı`, `Üretken`, `Kozmik`, `Yoğunluk` ve tüm Türkçe arşiv kategorileri
- **Atmosferik Işıklandırma, Menü Konumu (`Üst/Alt/Sol/Sağ`) & Klavye Kısayolları** (`1–8`, `Z`, `Space`, `?`, `Esc`)
- **JSON Yedekleme & Yerel HTML Kitap Seçici** — Ayarlar → **Yedekleme (JSON)** ve **Genel → HTML Dosyası Seç…**

> **Platform Notu:** Hafif Plasma 6 eklentisinde `QtWebEngine` ve tarayıcı OAuth oturumu bulunmadığından **Google Auth / Bulut Senkronu**, **Yanlış Sorular Kitabı editörü** ve gömülü **WebAudio Ortam Sesleri / YouTube / Spotify oynatıcıları** yerel panelde doğrudan çalıştırılmak yerine `KİTAP`, `WEB` ve Ortam başlatıcı düğmeleriyle tarayıcıda açılır.

## Güncelleme (CachyOS / fish)

```fish
odak-guncelle
```
(İlk kez kuruyorsan: `alias --save odak-guncelle 'git -C ~/Odak-V2 pull && ~/Odak-V2/odak-widgets-version/install.sh && systemctl --user restart plasma-plasmashell'`)
