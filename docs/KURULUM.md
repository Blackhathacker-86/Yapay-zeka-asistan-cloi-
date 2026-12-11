# Cloi Kurulum Rehberi (iPhone 15)

Bu rehber Cloi'yi **Kestirmeler (Shortcuts)** uygulamasında kurar. Bilgisayar ya da sunucu gerekmez. Yaklaşık 30-40 dakika sürer.

---

## 0. Neler gerekli?

| Gerekli | Nereden |
|---|---|
| iOS 18 veya üstü | Ayarlar → Genel → Yazılım Güncelleme |
| Kestirmeler uygulaması | Telefonda yüklü gelir (silindiyse App Store) |
| Claude API anahtarı | https://console.anthropic.com → **API Keys** → *Create Key* (`sk-ant-...` ile başlar). Hesaba biraz kredi yüklemek gerekir (**Billing**). |

**Maliyet:** Her soru yaklaşık 1-2 kuruş dolar (0,01-0,02 $) tutar. Console'da aylık harcama limiti koyabilirsin.

> ⚠️ API anahtarı bir şifre gibidir. Kestirmeyi **kimseyle paylaşma**, çünkü anahtar içinde yazılı.

---

## 1. Kestirmeyi oluştur

Kestirmeler → sağ üstte **+** → adını **Cloi** koy (üstteki isme dokun → *Yeniden Adlandır*).

Aşağıdaki eylemleri **sırayla** ekle. Eylemleri alttaki arama çubuğuna adını yazarak bulursun. Değişkenlere *Değişken Ayarla (Set Variable)* ile isim verdiğimizde, sonraki adımlarda o isme dokunarak kullanırsın.

> İngilizce arayüz kullanıyorsan eylem adları parantez içinde.

### A. Hazırlık

1. **Metin (Text)** → içine API anahtarını yapıştır.
   **Değişken Ayarla (Set Variable)** → adı: `anahtar`
2. **Metin (Text)** → içine bu projedeki `cloi/system_prompt.txt` dosyasının **tamamını** yapıştır.
   **Değişken Ayarla** → adı: `sistem`
3. **Dosyayı Al (Get File)** → Konum: *Kestirmeler (Shortcuts)* klasörü, yol: `cloi_hafiza.txt`.
   Eylemi aç (>) ve **"Bulunamazsa Hata Ver" (Error If Not Found) KAPALI** olsun.
   **Değişken Ayarla** → adı: `gecmis`

### B. Dinle

4. **Metni Dikte Et (Dictate Text)** → Dil: *Türkçe*, Dinlemeyi Durdur: *Duraklamadan Sonra (After Pause)*.
   **Değişken Ayarla** → adı: `soylenen`
5. **Geçerli Tarih (Current Date)** → **Tarihi Biçimlendir (Format Date)** → Özel (Custom): `yyyy-MM-dd HH:mm, EEEE`
   **Değişken Ayarla** → adı: `simdi`
6. **Metin (Text)** → şunu yaz (köşeli parantezler değişken; dokunup ekle):
   ```
   Şu an: [simdi]
   Geçmiş:
   [gecmis]
   Kullanıcı: [soylenen]
   ```
   **Değişken Ayarla** → adı: `mesaj`

### C. Claude'a sor

7. **URL İçeriğini Al (Get Contents of URL)**
   - URL: `https://api.anthropic.com/v1/messages`
   - Yöntem (Method): **POST**
   - **Başlıklar (Headers)** → 4 tane ekle:

     | Anahtar | Değer |
     |---|---|
     | `x-api-key` | [anahtar] değişkeni |
     | `anthropic-version` | `2026-10-21` |
     | `anthropic-beta` | `server-side-fallback-2026-07-01` |
     | `content-type` | `application/json` |

   - **İstek Gövdesi (Request Body)**: **JSON** → alanlar:

     | Anahtar | Tür | Değer |
     |---|---|---|
     | `model` | Metin | `claude-opus-5-5` |
     | `max_tokens` | Sayı | `4000` |
     | `fallbacks` | Metin | `default` |
     | `system` | Metin | [sistem] değişkeni |
     | `output_config` | Sözlük | içine: `effort` (Metin) = `low` |
     | `messages` | Dizi (Array) | içine 1 **Sözlük** öğesi: `role` (Metin) = `user`, `content` (Metin) = [mesaj] değişkeni |

   **Değişken Ayarla** → adı: `ham`

### D. Cevabı çöz

Claude'un cevabında önce "düşünme" blokları gelebilir. Biz sadece `text` türündeki bloğu alacağız.

8. **Sözlük Değerini Al (Get Dictionary Value)** → anahtar: `content`, kaynak: [ham]
9. **Her Biri ile Tekrarla (Repeat with Each)** → (8'in sonucu ile)
   - içinde: **Sözlük Değerini Al** → anahtar `type`, kaynak: *Tekrarlanan Öğe (Repeat Item)*
   - **Eğer (If)** → sonuç **şuna eşit:** `text`
     - **Sözlük Değerini Al** → anahtar `text`, kaynak: *Tekrarlanan Öğe*
     - **Değişken Ayarla** → adı: `yanit`
   - **Eğer Sonu (End If)**
   - **Tekrarlama Sonu (End Repeat)**
10. **Girdiden Sözlük Al (Get Dictionary from Input)** → girdi: [yanit]
    **Değişken Ayarla** → adı: `sonuc`
11. Beş kez **Sözlük Değerini Al** + **Değişken Ayarla** yap (kaynak hep [sonuc]):

    | Anahtar | Değişken adı |
    |---|---|
    | `cevap` | `cevap` |
    | `eylem` | `eylem` |
    | `hedef` | `hedef` |
    | `icerik` | `icerik` |
    | `zaman` | `zaman` |

12. **Güvenlik ağı:** **Eğer** [cevap] *değeri yoksa (does not have any value)* → **Metin** [yanit] → **Değişken Ayarla** `cevap` → **Eğer Sonu**.
    (Claude bir sebeple JSON dışında cevap verirse yine de konuşur.)

### E. Eylemi yap

Her biri **ayrı** bir *Eğer … Eğer Sonu* bloğu. Koşul hep: **[eylem] şuna eşit: …**

| [eylem] = | İçine eklenecek eylem(ler) |
|---|---|
| `url_ac` | **URL'leri Aç (Open URLs)** → [hedef] |
| `ara` | **Kişileri Bul (Find Contacts)** → *Ad şunu içerir* [hedef], Sınır: 1 → **Ara (Call)** → (bulunan kişi) |
| `mesaj` | **Kişileri Bul** → *Ad şunu içerir* [hedef], Sınır: 1 → **Mesaj Gönder (Send Message)** → mesaj: [icerik], alıcı: (bulunan kişi). *Çalışırken Göster* açık kalırsa göndermeden önce onay ister (önerilir). |
| `hatirlatici` | **Yeni Anımsatıcı Ekle (Add New Reminder)** → başlık: [icerik], *Uyar (Alert)*: Zamanında → tarih: [zaman] |
| `alarm` | **Alarm Oluştur (Create Alarm)** → saat: [zaman], etiket: [icerik] |
| `zamanlayici` | **Zamanlayıcıyı Başlat (Start Timer)** → [hedef] dakika |
| `not` | **Not Oluştur (Create Note)** → [icerik] |
| `takvim` | **Yeni Etkinlik Ekle (Add New Event)** → başlık: [icerik], başlangıç: [zaman], bitiş: [zaman] + 1 saat (**Tarihi Ayarla (Adjust Date)** ile) |
| `fener` | **Eğer** [hedef] = `ac` → **El Fenerini Ayarla (Set Flashlight)**: Aç / **Değilse** → Kapat |
| `parlaklik` | **Parlaklığı Ayarla (Set Brightness)** → [hedef] |
| `hafiza_sil` | **Metin** (boş) → **Dosyayı Kaydet (Save File)** → Kestirmeler/`cloi_hafiza.txt`, *Üzerine Yaz (Overwrite)* AÇIK, *Kaydetme Yerini Sor* KAPALI |

### F. Konuş ve hatırla

13. **Metni Seslendir (Speak Text)** → [cevap]. Eylemi aç → Dil: Türkçe, ses olarak istediğin sesi seç.
14. **Metin** →
    ```
    Kullanıcı: [soylenen]
    Cloi: [cevap]
    ```
    **Metin Dosyasına Ekle (Append to Text File)** → Kestirmeler/`cloi_hafiza.txt`, *Yeni Satır Ekle* açık.

Bitti! ▶️ tuşuna basıp dene: *"Yarın saat 9'da toplantıyı hatırlat"*.

İlk çalıştırmada iOS her izin için sorar (Mikrofon, Kişiler, Anımsatıcılar, api.anthropic.com'a bağlanma…). Hepsine **Her Zaman İzin Ver** de. Bu, Cloi'nin "her şeye erişmesi" için iPhone'da verilebilecek en geniş izin.

---

## 2. Seslenince açılsın ("Cloi!")

| Yöntem | Nasıl | Not |
|---|---|---|
| **Sesli Kestirmeler (Vocal Shortcuts)** ⭐ | Ayarlar → Erişilebilirlik → **Sesli Kestirmeler** → Kur → *Kestirme* → **Cloi** → "Cloi" ifadesini 3 kez söyleyerek kaydet | "Hey Siri" demeden sadece **"Cloi"** dersin. JARVIS'e en yakın yöntem bu. |
| Siri | **"Hey Siri, Cloi"** | Ek ayar gerekmez, kestirmenin adı yeterli. |
| Arkaya Dokunma | Ayarlar → Erişilebilirlik → Dokunma → **Arkaya Dokunma** → Çift Dokunma → Cloi | Telefonun arkasına 2 kez vur. |
| Ana ekran | Kestirmeler → Cloi'ye basılı tut → Paylaş → **Ana Ekrana Ekle** | Uygulama gibi bir simge çıkar. |

> iPhone 15'te (Pro olmayan modelde) Eylem Düğmesi (Action Button) yok. Bu yüzden Sesli Kestirmeler ya da Arkaya Dokunma en pratik seçenek.

---

## 3. Sohbet modu (isteğe bağlı)

Cloi'nin her cevaptan sonra seni tekrar dinlemesi için: 4. adımdan 14. adıma kadar her şeyi seç ve **Tekrarla (Repeat)** → *10 kez* içine al. 4. adımdan hemen sonra şunu ekle: **Eğer** [soylenen] *şunu içerir* `teşekkürler` → **Kestirmeyi Durdur (Stop This Shortcut)**.

---

## 4. Sorun giderme

| Belirti | Çözüm |
|---|---|
| "authentication_error" | API anahtarı yanlış ya da eksik kopyalanmış. |
| "credit balance is too low" | Console → Billing'den kredi yükle. |
| Cloi tuhaf/uzun JSON okuyor | 9. adımdaki `text` kontrolünü ve 11. adımdaki anahtar adlarını kontrol et. |
| Hatırlatıcı yanlış saate kuruluyor | 5. adımdaki tarih biçimi tam olarak `yyyy-MM-dd HH:mm, EEEE` olmalı. |
| Cevaplar yavaş | Normal: ilk cevap 2-5 saniye sürebilir. Daha hızlı ve ucuz istersen `model` değerini `claude-haiku-5-5` yap (o zaman `fallbacks` satırını ve `anthropic-beta` başlığını sil). |
| Hafıza çok büyüdü | "Cloi, hafızanı sil" de. |

Bilgisayarın varsa, iPhone'a kurmadan önce anahtarını `scripts/test_cloi.sh` ile deneyebilirsin (README'ye bak).
