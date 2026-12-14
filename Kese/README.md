# Kese: iPhone için gelir-gider takibi

Harcamanı 3 saniyede kaydettiğin, bütçeni ve yatırımlarını tek yerde gördüğün bir iOS uygulaması. SwiftUI ve SwiftData ile yazıldı. Sunucu ya da hesap yok, tüm veriler telefonda kalır.

## Özellikler

**Ücretsiz**
- **Hızlı ekleme:** Tutar, kategori çipleri, Bugün / Dün / 2 gün önce / takvim, not.
- **Hızlı yaz:** `250 market`, `dün 90 kahve`, `migros 1.250,50` ya da `+52000 maaş` yazarsın; tutar, kategori, tarih ve not kendiliğinden dolar.
- **Siri, Arkaya Dokunma, Eylem Düğmesi, Denetim Merkezi:** "Hey Siri, Kese ile harcama ekle" → "250 market" → kaydedildi. Uygulamayı açman gerekmez (App Intents).
- **Özet ekranı:** Ay ay gezinme, harcanan / gelir / kalan, kategori halka grafiği, son kayıtlar.
- **Aylık bütçe:** Kalan tutar ve günlük harcama hakkı.
- **Geçmiş:** Arama, dönem (bu ay / geçen ay / son 3 ay / tümü), gider-gelir ve kategori filtreleri, gün gün gruplama, kaydırarak silme, dokunarak düzenleme.
- **Sabit ödemeler ve gelirler:** Kira, fatura, abonelik, maaş. Günü gelince otomatik kaydedilir (ücretsiz planda 3 adet).
- **Meydan okumalar:** "7 gün dışarıdan yemek yok" gibi hedefler, seriler ve kazanılan rozetler.
- **Kategoriler:** Ekle, düzenle, sırala; simge, renk ve "Hızlı yaz" için anahtar kelimeler.
- **Bildirimler:** Bütçenin %80'ine gelince ve aşınca uyarı, akşam hatırlatıcısı, haftalık özet.
- **Widget'lar:** Ana ekranda "Bu ay" (harcanan, kalan bütçe, bugün, en çok harcanan kategoriler) ve "Hızlı ekle" (tek dokunuşla ekleme ekranı; orta boyda kategoriyi de seçersin). Kilit ekranında bütçe halkası, ay toplamı ve "+" düğmesi.
- **Face ID kilidi**, açık / koyu / sistem tema, 12 para birimi.
- **Yedekleme:** JSON yedek al / geri yükle, Excel'e CSV aktar.

**Kese Pro**: taksit takibi, ödeme yöntemleri, kategori bütçeleri, sınırsız sabit ödeme, iki aydan eski geçmiş, akıllı öngörüler ("Bu hafta Yemek normalin %45 üstünde"), yıllık rapor, ay sonu bildirimi, vurgu rengi.

**Kese Premium**: Pro'nun tamamı ve **portföy**: kripto, döviz, altın, fon, hisse, mevduat, gayrimenkul. Ortalama maliyet, kâr/zarar, dağılım grafiği. Kripto (CoinGecko), döviz ve gram altın (open.er-api.com) için canlı fiyat.

## Çalıştırma

Gerekenler: **Mac + Xcode 16 veya üstü** (iOS uygulaması yalnızca Mac'te derlenir). Uygulama iOS 17 ve üstünde çalışır.

1. Bu klasördeki `Kese.xcodeproj` dosyasını Xcode ile aç.
2. Sol üstten **Kese** projesi → **Signing & Capabilities** → **Team** kısmından Apple Kimliğini seç. Bunu iki hedef için de yap: **Kese** ve **KeseWidgetExtension**.
   - "Bundle identifier" ya da "App Group" hatası alırsan kimliği tek yerden değiştir: **Kese** projesi (hedef değil) → **Build Settings** → `APP_BUNDLE_ID_BASE` değerini kendine özel bir şeyle değiştir (ör. `com.adin.kese`). Uygulama, widget (`….widget`) ve App Group (`group.…`) bu değerden türetilir. General sekmesindeki Bundle Identifier alanını elle değiştirme; widget'ın kimliği uygulamayla uyuşmaz ve derleme hata verir.
3. Üstteki cihaz menüsünden iPhone simülatörünü ya da kabloyla bağlı iPhone'unu seç → ▶︎ (Cmd+R).
   - Kendi iPhone'unda ilk açılışta: iPhone Ayarlar → Genel → VPN ve Cihaz Yönetimi → geliştirici uygulamasına güven.
   - Ücretsiz Apple Kimliği ile kurulan uygulama 7 günde bir yeniden yüklenmek ister. Bu sınır ücretli geliştirici hesabında yok.

### Pro / Premium'u test etmek

- **En kolayı:** Debug derlemesinde Ayarlar'ın en altında **Geliştirici → "Pro + Premium'u aç (test)"** anahtarı var. Aynı yerde **"Örnek veri ekle"** de var; boş uygulamada grafikleri görmek için kullan.
- **Gerçek satın alma akışı:** Xcode'da **Product → Scheme → Edit Scheme… → Run → Options → StoreKit Configuration → `Kese.storekit`** seç. Simülatörde ödeme ekranı, 1 haftalık deneme ve geri yükleme çalışır, para çekilmez.

### Widget'ı eklemek

Uygulamayı bir kez aç (widget'ın göstereceği özeti o yazar). Sonra ana ekranda boş bir yere basılı tut → sol üstte **Düzenle → Widget ekle** → **Kese**. Kilit ekranı için kilit ekranına basılı tut → **Özelleştir → Kilit Ekranı → widget alanı**.

- Widget, uygulamayla verileri **App Group** üzerinden paylaşır. Xcode'da Signing & Capabilities'te iki hedefte de **App Groups** altında `group.<senin kimliğin>` görünmeli.
- Kişisel (ücretsiz) takımda App Group sorun çıkarırsa iki hedefin **Signing & Capabilities** sekmesinden **App Groups** yeteneğini kaldır. Uygulama yine çalışır; "Hızlı ekle" widget'ı da çalışır ama "Bu ay" widget'ı "Kese'yi bir kez aç" yazısında kalır, çünkü verileri okuyamaz.
- Widget'a dokunmak uygulamayı `kese://` bağlantısıyla açar: `kese://add`, `kese://add?category=Market`, `kese://add?kind=income`, `kese://summary`. Face ID kilidi açıksa bağlantı kilit açıldıktan sonra işlenir.

### Hızlı eklemeyi denemek

Uygulamayı bir kez açtıktan sonra Kestirmeler uygulamasında **Kese** altında "Hızlı harcama", "Harcama ekranı" ve "Gelir ekle" görünür. Kurulum adımları uygulamada: **Özet → Hızlı eklemeyi kur** ya da **Ayarlar → Hızlı ekleme**.

## App Store'a göndermeden önce

- [ ] Apple Developer Program üyeliği (yıllık 99 $).
- [ ] App Store Connect'te uygulamayı oluştur, aynı ürün kimlikleriyle abonelikleri ekle: `kese.pro.yearly`, `kese.pro.monthly`, `kese.pro.lifetime` (tek seferlik), `kese.premium.yearly`, `kese.premium.monthly`. Hepsi tek abonelik grubunda olsun: Premium üst seviye, Pro alt seviye.
- [ ] Kendi gizlilik politikanı yayınla ve adresini `Features/Paywall/PaywallView.swift` içindeki `LegalLinks.privacy` alanına yaz.
- [ ] `APP_BUNDLE_ID_BASE` değerini kendi alan adınla değiştir; App Group (`group.…`) Apple Developer hesabında kayıtlı olsun.
- [ ] İstersen fiyatları değiştir (`Kese.storekit` ve App Store Connect).

## Proje yapısı

```
Kese/
├── Kese.xcodeproj
├── Kese.storekit                 StoreKit test yapılandırması (yerel test)
├── Kese-Info.plist               kese:// bağlantı şeması, App Group adı
├── Kese.entitlements             App Group (uygulama)
├── KeseWidget-Info.plist         Widget eklentisinin tanımı
├── KeseWidgetExtension.entitlements  App Group (widget)
├── Shared/                       Uygulama ve widget'ın ortak kodu
│   ├── Formatting.swift          Para, tarih ve metin biçimlendirme, ayar anahtarları
│   ├── ColorHex.swift            "#5FD39B" → Color
│   └── WidgetSnapshot.swift      Widget'ın okuduğu küçük özet, App Group, kese:// bağlantıları
├── KeseWidget/                   Widget eklentisi: "Bu ay" ve "Hızlı ekle"
└── Kese/
    ├── App/                      Giriş noktası, uygulama içi yönlendirme, bağlantı işleme
    ├── Models/                   SwiftData modelleri: Record, EntryCategory, RecurringItem, Asset, Challenge
    ├── Data/                     Kalıcılık, "Hızlı yaz" ayrıştırıcı, sabit ödeme motoru, analiz ve öngörüler
    ├── Services/                 StoreKit 2, bildirimler, yedekleme/CSV, canlı fiyat, Face ID, widget eşitleme
    ├── Intents/                  Siri / Kestirmeler (App Intents)
    ├── UI/                       Tema, ortak bileşenler, ana sekme yapısı
    ├── Features/                 Özet, Ekle/Düzenle, Geçmiş, Portföy, Ayarlar, Satın alma ekranı
    └── Assets.xcassets           Uygulama simgesi ve vurgu rengi
```

Widget veritabanını hiç açmaz. Uygulama her kayıttan sonra küçük bir özet (`WidgetSnapshot`) yazar, widget onu okur. Gece yarısı "bugün" kendiliğinden sıfırlanır.

## Sonraki adımlar için fikirler

- Widget'tan uygulamayı açmadan harcama ekleme (iOS 17 etkileşimli widget düğmeleri) ve Canlı Etkinlik.
- iCloud ile otomatik yedek / cihazlar arası eşitleme (SwiftData + CloudKit).
- Krediler, borç / alacak ve birikim hedefleri ekranları.
- İngilizce dil desteği (String Catalog).
