# Odak HUD — CachyOS / KDE Plasma 6 Widget (`org.odak.hud`)

Bu klasör, **Odak v2** web/mobil uygulamasının masaüstü widget (KDE Plasma 6 / Qt 6 Plasmoid) sürümüdür. Kök dizindeki web/PWA dosyalarından tamamen ayrı çalışır; web derlemesini veya canlı uygulamayı etkilemez.

## Özellikler

- **Geri Sayım:** Hedef tarihe kalan gün/saat/dakika/saniye, flip/sade rakam stili ve ilerleme çubuğu.
- **Saat:** 24/12 saat biçimli flip/sade saat, tarih, haftanın günü, yılın günü/haftası ve saat dilimi.
- **Kronometre:** Saliseli kronometre ve tur (lap) kayıtları.
- **Odak (Serbest & Pomodoro):** Ders seçimi, çalışma/mola takibi, kısa/uzun mola, çift tıkla onaylı sıfırlama ve otomatik kayıt.
- **Notlar:** Masaüstünde hızlı not alma, düzenleme, sabitleme ve silme.
- **İlerleme:** Günlük/haftalık hedef özeti, seri (streak), son 7 gün grafiği ve ders dağılımı.
- **Tema ve Ayarlar:** `Obsidian`, `Ocean` ve `Sistem (Açık)` temaları, vurgu rengi seçici, opaklık ve Pomodoro ayarları.
- **Panel ve Masaüstü Desteği:** Panelde kompakt özet (`CompactRepresentation`), masaüstünde tam HUD kartı (`FullRepresentation`).

## CachyOS Kurulum ve Güncelleme

```bash
git pull
cd odak-widgets-version
chmod +x install.sh
./install.sh
```

Ardından masaüstünde: **Sağ tık → Masaüstünü Düzenle → Araç Ekle → Odak HUD**.

Hızlı test için pencere içinde çalıştırmak istersen:

```bash
plasmawindowed org.odak.hud
```

## Dosya Yapısı

```text
odak-widgets-version/
├── metadata.json
├── install.sh
├── README.md
└── contents/
    ├── config/          # main.xml (kalıcı ayar/veri şeması) ve config.qml
    ├── code/            # Theme.js ve Format.js yardımcı modülleri
    └── ui/              # main.qml, kompakt/tam görünüm, FlipDigit, 6 sekme ve ayar sayfaları
```
