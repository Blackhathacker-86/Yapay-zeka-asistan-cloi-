# Cloi: iPhone için kişisel yapay zeka asistanı

Iron Man'deki JARVIS'ten esinlenen, Türkçe konuşan bir sesli asistan. **"Cloi"** dediğinde seni dinler, Claude ile düşünür, sesli cevap verir ve telefonda işlem yapar.

## Cloi neler yapabilir?

- 🗣️ Sesli soru-cevap ve sohbet (önceki konuşmaları hatırlar)
- 📞 Rehberdeki birini arar, 💬 mesaj gönderir
- ⏰ Alarm, zamanlayıcı, 📋 anımsatıcı, 📅 takvim etkinliği, 📝 not oluşturur
- 📱 Uygulama açar: WhatsApp, Instagram, YouTube, Spotify, Haritalar (yol tarifi), Mail…
- 🔦 Feneri açıp kapatır, ekran parlaklığını ayarlar
- 🔎 Google'da arama yapar

## Önemli: iPhone'un sınırları

Apple, hiçbir uygulamanın telefonun **tamamına** erişmesine izin vermez. Kendi uygulamalarına bile vermez. Bu yüzden şunlar **mümkün değil**:

- Başka uygulamaların içini okumak (ör. WhatsApp mesajlarını okumak, Instagram'da senin yerine gezinmek)
- Telefon kilitliyken her şeyi sessizce yapmak (iOS bazı işlemlerde onay ister)
- Kendi "uyandırma kelimesi" olan sürekli dinleyen bir uygulama

Cloi bunun yerine iPhone'un resmi otomasyon sistemi **Kestirmeler (Shortcuts)** üzerinden çalışır. Bu, iOS'ta mümkün olan en geniş erişim. iOS 18'deki **Sesli Kestirmeler** özelliği sayesinde "Hey Siri" bile demeden sadece **"Cloi"** demen yeterli.

## Nasıl çalışır?

```
"Cloi!"  →  Kestirmeler seni dinler (dikte)
         →  Söylediğin + tarih + geçmiş  →  Claude API
         →  Claude JSON döner: {cevap, eylem, hedef, icerik, zaman}
         →  Kestirme eylemi yapar (ara / alarm / uygulama aç…)
         →  Cevabı sesli okur ve hafızaya yazar
```

## Kurulum

👉 **[docs/KURULUM.md](docs/KURULUM.md)**: iPhone'da adım adım kurulum (yaklaşık 30-40 dakika).

## Dosyalar

| Dosya | Ne işe yarar |
|---|---|
| `cloi/system_prompt.txt` | Cloi'nin kişiliği ve kuralları. Kestirmeye yapıştırılır. Değiştirerek Cloi'yi kişiselleştirebilirsin. |
| `cloi/request_body.json` | Claude API'ye giden isteğin şablonu (kestirmedeki 7. adım). |
| `scripts/test_cloi.sh` | Bilgisayardan API anahtarını ve Cloi'nin cevaplarını test etmek için. |
| `docs/KURULUM.md` | Kurulum rehberi. |

## Bilgisayardan test (isteğe bağlı)

```bash
export ANTHROPIC_API_KEY="sk-ant-..."
./scripts/test_cloi.sh "Yarın sabah 8'de annemi aramayı hatırlat"
```

Beklenen çıktı:

```json
{ "cevap": "Tamamdır, yarın 08:00 için hatırlatıcı kurdum.", "eylem": "hatirlatici", "hedef": "", "icerik": "Annemi ara", "zaman": "2026-12-12 08:00" }
```

## Yeni yetenek eklemek

1. `cloi/system_prompt.txt` dosyasındaki **EYLEMLER** listesine yeni bir eylem adı ekle (ör. `"muzik_cal"`).
2. Kestirmede, E bölümüne `[eylem] = muzik_cal` için yeni bir *Eğer* bloğu ekle ve içine istediğin Kestirmeler eylemini koy.

## Bu depodaki diğer proje: Kese

👉 **[Kese/](Kese/README.md)**: SwiftUI ile yazılmış gelir-gider takip uygulaması (iOS 17+). Hızlı ekleme, Siri, bütçeler, sabit ödemeler, taksitler, meydan okumalar, yıllık rapor, portföy ve StoreKit 2 ile Pro/Premium.
