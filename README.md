# Odak V2 — Ticking Horizon & Focus HUD

Modern, odaklanma odaklı, modüler masaüstü ve web HUD (Heads-Up Display) platformu. Hedef geri sayımları, Pomodoro ve çalışma takibi, sistem telemetrisi, medya kontrolü, çalışma asistanı ve çevrimdışı PWA desteğini tek bir zarif arayüzde birleştirir.

![Odak V2 Masaüstü Master HUD](public/assets/odak-dashboard-preview.png)

---

## 📸 Görsel Galeri

| Masaüstü Master HUD | Serbest Widget Yerleşimi | Masaüstü Entegrasyonu |
| :---: | :---: | :---: |
| ![Masaüstü Master HUD](public/assets/odak-dashboard-preview.png) | ![Pano Özelleştirme](public/assets/odak-hud-widgets.png) | ![Masaüstü Görünüm](public/assets/odak-desktop-setup.png) |
| Canlı hava durumu, hesap makinesi, odak, sistem monitörü, medya | 120 FPS akıcı ve serbest boyutlandırılabilir widget ızgarası | Günlük çalışma ortamı ve çoklu araç entegrasyonu |

---

## 🚀 Öne Çıkan Özellikler

### 🖥️ Akıcı & Serbest Boyutlandırılabilir Pano (Dashboard)
- **Sıfır Gecikmeli Boyutlandırma:** Sabit ölçek kısıtlaması olmaksızın, sağ kenar, alt kenar ve köşeden 120 FPS akıcı ve hassas piksel/yüzde boyutlandırması.
- **1x1 Mini Kutucuktan Tam Ekrana:** Her widget'ı ister 1x1 mini HUD paneli, ister 1/4, 1/3, 1/2, 2/3 veya tam genişlikte yerleştirme.
- **Yan Yana Kusursuz Yaslanma:** Yoğun ızgara akışı sayesinde widget'lar arasında boşluk kalmaz; arayüz kompakt ve düzenli kalır.
- **Hazır Profiller:** Masaüstü Master HUD, Kütüphane Modu, Deneme Sınavı, Sabah Rutini ve sınırsız özel profil kaydetme.

---

### ⏱️ Zaman & Odaklanma Araçları
- **Ufuk Geri Sayımı (Horizon Countdown):** D-DIN fontlu flip-card animasyonu veya kart tasarımıyla büyük hedeflere kalan gün, saat, dakika, saniye ve salise sayacı.
- **Canlı Dijital & Flip Saat:** 12/24 saat formatı, gün/hafta numaraları, yılın günü ve miladi/hicri takvim bilgisi.
- **Çalışma & Mola (Pomodoro / Serbest Mod):** Akıllı geçişli çalışma ve dinlenme süreleri, günlük toplam süre kaydı.
- **Hassas Kronometre:** Tur (Lap) ve split kayıtları, milisaniye hassasiyetinde canlı zamanlayıcı.
- **Hedefler (Milestones):** Sınav, tatil veya proje teslim tarihleri için çoklu renkli geri sayım paneli.

---

### 🛠️ Masaüstü & Sistem Donanım Paneli
- **Sistem Monitörü:** CPU ve RAM yük yüzdeleri, anlık indirme (Download) ve yükleme (Upload) hız grafiği.
- **Çoklu Monitör Parlaklık Denetimi:** 3 ayrı monitörün parlaklık seviyesini tek kaydırıcıyla anında yönetme.
- **Hızlı Hesap Makinesi:** Standart ve bilimsel mod (trigonometri, logaritma, üs, kök) ve hesaplama geçmişi kaydı.
- **Canlı Hava Durumu:** Open-Meteo destekli GPS veya şehir arama, 7 günlük tahmin, saatlik sıcaklık, rüzgar ve yağış ihtimali.
- **Diyanet Namaz Vakitleri:** İl/ilçe bazlı namaz vakitleri ve bir sonraki vakte canlı kalan süre sayacı.

---

### 🎵 Medya & Odaklanma Sesleri
- **Doğal Odak Sesleri (Mixer):** Yağmur, okyanus dalgası, şömine, beyaz ve kahverengi gürültü katmanlarını birbiriyle karıştırabilen çok kanallı ses mikseri.
- **YouTube Oynatıcı:** Arka planda kesintisiz çalan YouTube video veya çalma listesi entegrasyonu.
- **Spotify Premium Bağlantısı:** Kişisel çalma listelerini ve şarkıları arayüzden doğrudan seçip oynatma.

---

### 📚 Çalışma & Ders Takip Araçları
- **Soru Sayacı:** Günlük soru hedefi, branş bazlı doğru/yanlış kayıtları ve istatistik çubukları.
- **Konu Takibi & Aralıklı Tekrar:** 1-3-7-14 gün bilimsel aralıklı tekrar (Spaced Repetition) algoritmasıyla konu tamamlama takibi.
- **Akıllı Not Defteri (NotyDeck):** Renkli yapışkan notlar, yapılacaklar listesi ve görev yönetimi.
- **Diyanet & Resmi Tatiller Takvimi:** Ay görünümü, resmi tatiller, dini bayramlar ve kişisel etkinlikler.

---

### ☁️ Bulut Senkronizasyonu & PWA
- **Firebase Firestore:** Oturum açıldığında tüm pano düzenleri, notlar, çözülen sorular ve çalışma süreleri cihazlar arasında anında eşitlenir.
- **PWA (Progressive Web App):** Çevrimdışı çalışabilme desteği ve masaüstüne/telefona tek tıkla uygulama olarak yüklenebilme.

---

## 💻 Kurulum ve Geliştirme

Projeyi yerel bilgisayarınızda çalıştırmak için:

```bash
# Bağımlılıkları yükleyin
npm install

# Geliştirme sunucusunu başlatın (port 3000)
npm run dev

# Üretim için derleyin
npm run build
```

---

## 📜 Lisans & Teşekkürler

- GPL-3.0 Lisansı ile dağıtılmaktadır.
- Flip clock animasyon mantığı Aditya Gaurav'ın *Ticking Plasmoid* projesinden esinlenmiştir.
- D-DIN Condensed yazı tipi SIL Open Font License 1.1 kapsamındadır.
