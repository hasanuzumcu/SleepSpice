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

## Uyku Jetonu HUD & FX Vurgusu (Özel Palet İstisnası)
- **Açık Mavi (`#78E8FF`)** ve **Parlak Pembe (`#FF7AD9`)** tonları yalnızca **Uyku Jetonu** piksel ikonu (`10x10` / `12x12` px), 4 karelik kesikli parıltı (shimmer) döngüsü, kazanım/harcama parçacık efektleri ve huzurlu uyanış dağılma parıltısı için tanımlı özel vurgudur.
- Bu istisna sırasında dahi `Nearest` doku filtresi (`TEXTURE_FILTER_NEAREST`), keskin tam sayı `270x480` piksel ızgarasına hizalama ve sıfır bulanıklık/anti-aliasing/yumuşak degrade kuralı kesinlikle korunur.

## Tipografi
- Türkçe karakter destekli (ğ, ş, ı, İ, ö, ü, ç) piksel bitmap/TTF font zorunludur (örn. *Fusion Pixel* veya *Terminus*).