# Odak HUD — KDE Plasma 6 Widget (v2.4.0)

CachyOS / KDE Plasma 6 için geliştirilen **Odak HUD**, web sürümündeki araçları ve KDE Plasma 6 sistem widget'larını yerel performansla tek masaüstü panelinde birleştirir.

## Özellikler (v2.4.0)

- **Esnek & Sürükle-Bırak Pano (21 Widget)** — Web sürümü + KDE Plasma 6 sistem araçları:
  - **Yeni — Sistem Monitörü:** `CPU %`, `CPU Sıcaklık`, `CPU Frekans`, `İndirme`, `GPU %`, `GPU Sıcaklık`, `GPU Frekans`, `Yükleme`, `Fiziksel Bellek`, `Takas Belleği`, `Toplam İndirilen` ve `Disk Kullanımı` canlı grafikli (4×3) kart + `plasma-systemmonitor` kısayolu
  - **Yeni — Ortam Denetleyicisi (MPRIS):** Kapak görseli, çalınan parça/sanatçı, Oynat/Duraklat, Önceki, Sonraki, Karıştır ve Tekrarla (`playerctl` / `qdbus6`)
  - **Yeni — Ses Düzeyi:** **Aygıtlar** ve **Uygulamalar** sekmeleri, çıkış/mikrofon kaydırıcıları, sessize alma ve **`Sesi sonuna kadar aç (%150)`** anahtarı (`pactl` / `wpctl`)
  - **Yeni — Parlaklık ve Renk:** Ekran parlaklık kaydırıcıları, **Gece Işığı** aç/kapat + K sıcaklığı ve **Tema (Koyu Kip)** değiştirici
  - **Yeni — KDE Connect:** Bağlı cihazlar, pil/şarj durumu, **Çaldır (Telefonumu Bul)** ve KDE Connect başlatıcı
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
