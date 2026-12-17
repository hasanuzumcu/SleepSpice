# SleepSplice — Sanat ve Palet Kuralları

## Ekran Yerleşimi (270x480)
- Üst Bar (0–20 px): Oyun adı, Gece numarası, Vardiya saati.
- Üst Sahne (20–230 px): Dükkân penceresi, yağmur, duvar saati, lamba, müşteri ve diyalog kutusu.
- Alt Tezgâh (230–480 px): Sol kaset yuvası + frekans düğmesi, sağ osiloskop ekranı, 5 karelik kaydırılabilir şerit ve 4 alt aksiyon butonu (KES, YAMA, KOPYALA, OYNAT).

## 4 Müşteri Aurası — Ortam Paleti (HEX)
1. **Gece Mavisi (`midnight_blue`):** Koyu `#0B1020`, Orta `#1B2845`, Açık `#3E5C76`, Işık `#E09F3E`
2. **Mor (`violet_haze`):** Koyu `#140C1C`, Orta `#301B3F`, Açık `#6B3FA0`, Işık `#D4A5FF`
3. **Kızıl (`crimson_alert`):** Koyu `#1A090D`, Orta `#4A121C`, Açık `#8F1D2C`, Işık `#FF4D4D`
4. **Sarı (`amber_fog`):** Koyu `#1C150A`, Orta `#473314`, Açık `#8C621F`, Işık `#F4C95D`

## Ortak Vurgu ve Arayüz Renkleri
- Koyu Metal Teyp Gövdesi: `#181C24` / `#2A313D` / `#475263`
- Stabil Sinyal (Yeşil): `#39D98A`
- Anomali Sinyali (Kırmızı): `#FF3B4E`
- Metin Beyazı: `#E8ECF2`

## Genişletilmiş Neon-Noir Paleti (Faz 8+ — 32 Renge Kadar)
- Faz 8 ve sonrası için katı 16 renk sınırı **Genişletilmiş Neon-Noir Paleti (32 renge kadar, piksel-net ve `Nearest` filtreli)** olarak güncellenmiştir.
- **Kuşbakışı Sokak ve Zengin Gece Renkleri (`street_hub_overlay.gd`):**
  - Derin gece moru / çivit asfalt: `#0C0E1C`, `#121528`, `#181D34`, `#222845`
  - Koyu zümrüt / teal çatı ve kaldırım vurguları: `#0F242A`, `#17313B`, `#214552`, `#2F5F6E`
  - Islak su birikintisi neon yansımaları, **Uyku Jetonu** (`10x10` / `12x12` px), vitrin tabelası ve FX: Açık Mavi (`#78E8FF`, `#3698C4`) ve Parlak Pembe (`#FF7AD9`, `#A8388B`)
  - Sıcak turuncu-kehribar sokak lambası basamaklı haleleri ve vitrin/tente ışıltısı: `#FFB347`, `#FFE099`, `#B86F24`
  - Uyuyan apartmanlarda titreşen rüya pencereleri: Kehribar (`#FFB347`), Lavanta (`#C9A0FF`), Turkuaz (`#4CE0D2`), Soluk Pembe (`#FF9CEE`)
- **İç Tamir Sahnesi (`upper_scene_view.gd`):** Mevcut 4 auralı `aura_palette_swap.gdshader` geçişi bozulmaz; shader üzerinde ayrı bir piksel-net renkli detay katmanında uzak şehir ışıkları ve satın alınan sokak/vitrin geliştirmelerinin canlı renkleri gösterilir.
- Bu genişletilmiş palet sırasında dahi `Nearest` doku filtresi (`TEXTURE_FILTER_NEAREST`), keskin tam sayı `270x480` piksel ızgarasına hizalama ve sıfır bulanıklık/anti-aliasing/yumuşak degrade kuralı kesinlikle korunur.

## Tipografi
- Türkçe karakter destekli (ğ, ş, ı, İ, ö, ü, ç) piksel bitmap/TTF font zorunludur (örn. *Fusion Pixel* veya *Terminus*).