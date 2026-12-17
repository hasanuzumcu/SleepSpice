# SleepSplice — Oyun Tasarım İskeleti (v0.1)

## Temel Evren Kuralı (Bilinçaltı Yansıması)
- Dükkâna gelen ziyaretçiler sokaktan yürüyerek içeri giren fiziksel müşteriler değildir; o an yataklarında uyumakta olan insanların **bilinçaltı yansımalarıdır (REM projeksiyonları)**.
- Oyuncu alt tezgâhtaki analog teypte rüya kasetini sarıp tamir ederken ziyaretçinin fiziksel bedeni evinde uyumaya devam eder; kasetin durumu doğrudan uyuyan kişinin REM kararlılığını etkiler.
- Tamirin sonucu uyanışı belirler:
  - **Temiz Yama (`PATCH` / `COPY_PATCH`)**: Anı korunarak kâbus onarılır; bilinçaltı yansıması yumuşak açık mavi/pembe parıltıyla dağılarak kişi huzurla uyanır.
  - **Kesim (`CUT` / `COPY_CUT`)**: Kâbus durur ancak o ana ait anı silinir; yansıma buruk ve soluk şekilde çekilir.
  - **Yanlış Kare / Aşırı Isınma / Müdahalesiz (`WRONG_FRAME` / `OVERHEAT` / `UNTOUCHED`)**: Yansıma sert parazit sıçramasıyla kopar; uyuyan kişi sabahın köründe ter içinde sıçrayarak uyanır.

## Çekirdek Döngü
1. Ziyaretçi tezgâha gelir; arka plan ışığı ve yağmur ziyaretçinin **Rüya Aurasına** göre renk değiştirir.
2. Kısa diyalog ve portre ipuçları gösterilir (Üst %50).
3. Oyuncu alt ekrandaki **Analog Rüya Teybinde** başparmağıyla 5 karelik manyetik şeridi kaydırır (Scrubbing).
4. Osiloskop ve titreşim (haptic) yardımıyla bozuk kareyi bulur; gerekirse sol frekans düğmesiyle sinyali netleştirir.
5. Müdahale seçer: **KES (Cut)**, **YAMA (Patch)** veya **KOPYALA (Copy)**.
6. **OYNAT (Play)** ile sonucu doğrular ve sonraki müşteriye geçer. Vardiya sonunda **Sabah Notları** özetini okur.

## 4 Müşteri Renk Aurası ve Mekanik Etkisi
- `midnight_blue` (Gece Mavisi — Melankoli/Döngü): Standart tempo, net anomali.
- `violet_haze` (Mor — Halüsinasyon): Sahte kırmızı sinyaller içerir; frekans ayarı ile gerçek anomali ayırt edilir.
- `crimson_alert` (Kızıl — Travma/Panik): Süre baskısı aktiftir; kaset ısınmadan işlem bitirilmelidir.
- `amber_fog` (Sarı — Nostalji): Kesmek ağır duygusal kayıp yaratır; doğru duygu yaması gerekir.

## Kapsam (v1.0)
- Ana Hikâye: 5 Gece, toplam 12 ziyaretçi + oyuncunun kendi adını verdiği görevlinin siyah kasetinin finali (3 son).
- Ek Mod: Sonsuz Gece Vardiyası (prosedürel kaset arızaları).
- Gelir Modeli: Ücretsiz + isteğe bağlı ödüllü reklam (ekstra yama, +15sn süre, kaseti başa sarma). *Not: Reklam SDK'sı sadece son fazda eklenecek.*

## İleriki Fazlar İçin Kilitlenen Vizyon Notları
- Sınırsız sayıda tak-çıkar analog tamir mini-oyunu (oyun içinde oyun yapısı).
- Üst sahnedeki sabit diyalog kutusu ileride kaldırılacak; müşteri tezgâha yakın ve büyük görünecek, konuşmalar konuşma balonlarıyla yapılacak ve oyuncuya cevap seçenekleri sunulacak.
- Müşterilerin dükkâna geliş/gidiş animasyonları ve tamir sonucuna göre (mutlu, üzgün, öfkeli, korkulu) yüz ifadeleri olacak.
- Diyaloglar doğal, insansı ve yer yer gece vardiyasına uygun kuru mizah içerecek.
- Ekonomi ve Para Birimi Cilası: Nihai para birimi adı kesinleştirilip özel piksel görseli ve kazanma/harcama animasyonları eklenecek.
- Kuşbakışı Sokak Menüsü ve Dükkan Büyütme: Geceler arasında sokağın dışarıdan kuşbakışı göründüğü bir ana menü olacak; dükkan fiziksel/görsel olarak büyütülüp geliştirilebilecek, büyüdükçe kazanç ve gece başına gelen müşteri sayısı artacak.
- Güven / İtibar (Trust) Sistemi: Müşterilerin ve mahallenin dükkana duyduğu güven, tamir kalitesine göre artıp azalan ayrı bir metrik olarak takip edilecek.
- Büyük Neon Görsel Güncellemesi: İleri aşamada renk doygunluğu, neon tabelalar, cam yansımaları ve atmosfer efektleriyle kapsamlı görsel yükseltme yapılacak.
