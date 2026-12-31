# Odak HUD — KDE Plasma 6 Widget (v2.3.1)

CachyOS / KDE Plasma 6 için geliştirilen **Odak HUD**, web sürümündeki araçları yerel Qt 6 / QML performansıyla masaüstüne taşır.

## Özellikler (v2.3.1)

- **Esnek & Sürükle-Bırak Pano (16 Widget)** — Web sürümüyle birebir:
  - **Genişlik seçenekleri:** `1/4`, `1/3`, `1/2`, `2/3`, `3/4`, `Tam` ve hassas `− / +` (`±5%`)
  - **Yükseklik seçenekleri:** `1x` (`180px`), `2x` (`280px`), `3x` (`390px`) ve hassas `↕− / ↕+` (`±25px`)
  - **Canlı kenar & köşe boyutlandırma:** Düzenleme modunda **sağ kenar**, **alt kenar** veya sağ alt `◢` köşe tutamacından çekerek canlı `% · px` göstergesiyle boyutlandır (takılı kalma korumalı; rozet yalnızca aktif sürükleme sırasında görünür ve tıklandığında kapanır)
  - **Sürükle-Bırak & 4 yön sıralama:** `⋮⋮` tutamacını sürükleyip başka bir kartın üzerine bırak veya `←`, `→`, `↑`, `↓` oklarıyla taşı
  - **Uyumlu Pano Kartları:** Takvim (35/42 gün dinamik, eşit sütunlar), Hesap Makinesi (kısa yükseklikte kompakt tuşlar), Ezan Vakitleri (dar/geniş uyumlu 2/3 sütun) ve Hava Durumu duyarlı boyutlandırma
  - **Etkileşimli Notlar & Çoklu Hedefler kartları:** Doğrudan pano üzerinden `+ Not` / `+ Hedef` ekleyip silebilir, not sabitleyebilir veya karta tıklayarak ilgili sekmede açabilirsin
  - **Hazır profiller & özel profil kaydet/sil:** *Varsayılan*, *Kütüphane*, *Deneme Sınavı*, *Sabah Rutini*, *Hava & Ezan*
  - **16 Widget:** Saat, Geri Sayım, Bugün (`GoalRing`), Odak/Pomodoro, Mini Takvim, Notlar, Kronometre, İlerleme, Hava Durumu, Ezan Vakitleri, Hesap Makinesi (`MathEval.js`), Çoklu Hedefler, Günlük Niyet, Konu Takibi (tek tıkla Takvime ekle), Soru Sayacı ve Ortam/Medya başlatıcı
- **Ayarlanabilir Motivasyon Sözü & Genel Yazı Boyutu** — Ayarlar → Görünüm → **Motivasyon Sözü Boyutu** (`12–32px`, varsayılan `16px`) ve **Yazı Boyutu Ölçeği** (`%85–%140`) ile hem alt söz çubuğunu hem tüm sekmelerdeki yazıları dilediğin gibi büyütebilirsin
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
