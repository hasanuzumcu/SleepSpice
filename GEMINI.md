# Somnium Antigravity Geliştirme Kuralları

## Proje Özeti
- Motor: Godot 4.x (GDScript — C# kullanma).
- Tür: Dikey (Portrait) 2D piksel-noir rüya kaseti tamir oyunu (Mobil: iOS & Android).
- Taban Çözünürlük: 270x480 piksel.

## Kesin Görsel ve Piksel Kuralları (AI Slop Yasağı)
1. `default_texture_filter` her zaman `Nearest` (0) olmalıdır. Bulanıklık, anti-aliasing veya yumuşak degrade yasaktır.
2. Tüm sprite, UI ve fontlar aynı 270x480 piksel ızgarasına hizalanmalıdır (mixel yasak).
3. Ekran ölçekleme: `stretch/mode = "viewport"`, `stretch/aspect = "expand"`. Ana oyun alanı 270x480 güvenli dikdörtgen içinde merkezlenir.
4. Müşteriye göre değişen 4 arka plan renk teması (`midnight_blue`, `violet_haze`, `crimson_alert`, `amber_fog`) tek bir Palette Swap Shader ile yönetilir; renk geçişleri 1.2–1.5 saniyelik yumuşak lerp ile yapılır.

## Mimari ve Kod Standartları
1. Veri odaklı tasarım: Ziyaretçiler, kaset kareleri ve anomali kuralları kod içine gömülmez; `data/cases/*.json` veya Godot `Resource` (`.tres`) dosyalarından okunur.
2. Çoklu dil (i18n): Kodda veya `.tscn` dosyalarında ham Türkçe/İngilizce metin kullanılmaz. Tüm metinler `locales/tr.csv` üzerinden Godot `TranslationServer` anahtarlarıyla (`tr("KEY")`) çekilir.
3. Mobil dokunma ergonomisi: Alt %50 tek başparmakla kontrol edilir. Tüm tıklanabilir alanlar taban çözünürlükte en az 28x28 px olmalıdır.
4. Her yeni özellik öncesi kısa bir plan sun ve mevcut çalışan sahneleri bozmadan modüler ilerle.