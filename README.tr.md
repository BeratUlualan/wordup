# WordUp

*[English](README.md)*

Herhangi bir uygulamada metni seçin, kısayola basın, daha iyi halini küçük bir pencerede görün. WordUp zaten
sahip olduğunuz yapay zekâ aboneliğini kullanır, API anahtarı gerekmez.

<img src="docs/popup.png" width="520" alt="WordUp penceresi">

- **Altı stil:** Normal, Shorter (kısa), Formal (resmî), Friendlier (samimi), Grammar (yalnızca dil bilgisi) ve AI prompt (kaba bir isteği yapay zekâ için net bir talimata çevirir)
- **Çeviri:** kendi dilinizde yazın, sonucu başka bir dilde alın
- **Yeniden deneme:** Retry farklı bir versiyon verir, oklar öncekileri geri getirir
- **Metniniz değişmez:** yeni halini siz yapıştırana kadar aynı kalır

## Kurulum

**macOS** ve **Linux** (Ubuntu, Pardus ve diğer Debian tabanlı masaüstleri), terminalde:

```
curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash
```

**Windows 10 ve 11**, PowerShell'de:

```
irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1 | iex
```

Kurulum hangi yapay zekâyı kullandığınızı sorar, tarayıcıdan giriş yapmanıza yardım eder ve bir deneme yapar.
**Güncellemek** için aynı komutu tekrar çalıştırın. Ayarlarınız korunur.

## Kullanım

| | Seçili metin | Son kopyalanan metin |
|---|---|---|
| macOS | Ctrl + Option + Cmd + R | Ctrl + Option + Cmd + C |
| Windows | Ctrl + Alt + Shift + R | Ctrl + Alt + Shift + C |
| Linux | Ctrl + Alt + R | Ctrl + Alt + C |

İlk kısayolun çalışmadığı uygulamalarda ikincisini kullanın. Yapay zekâ, model, dil ve stil penceredeki dişliden değişir.

Linux'ta kısayollar GNOME, Cinnamon ve Xfce'de otomatik ayarlanır. Diğer masaüstlerinde kurulum, klavye
ayarlarınıza ekleyeceğiniz iki komutu gösterir.

## Pencere

| Düğme | Ne yapar? |
|---|---|
| Normal, Shorter, Formal, Friendlier, Grammar, AI prompt | Orijinal metninizi o stille yeniden yazar. Renkli olan, ekrandaki stildir |
| Kalem | Orijinal metni değiştirip yeniden yazdırır |
| Retry | Aynı stilde farklı bir versiyon verir |
| Oklar | Bütün versiyonlar arasında gezdirir |
| Copy | Ekrandaki versiyonu kopyalar ve pencereyi kapatır |
| Dişli | Ayarları açar |

<img src="docs/edit.png" width="520" alt="Orijinal metni düzenleme">

Bir düğmenin kısayolunu görmek için üzerine gelin. Esc, kopyalamadan kapatır.

## Ayarlar

<img src="docs/settings.png" width="480" alt="Ayarlar penceresi">

| Ayar | Ne yapar? | İpucu |
|---|---|---|
| **AI subscription** | Metninizi yazan yapay zekâ. "Not connected", aracı henüz kurulmamış demektir | Birini seçip **Save and sign in**'e basın |
| **Model** | O yapay zekânın hangi modelinin kullanılacağı. Her yapay zekâ kendi seçimini hatırlar | Default, kararı yapay zekâya bırakır. Küçük modeller çoğu zaman daha hızlıdır |
| **Your own command** | Yalnızca "Other" seçiliyse kullanılır. Komut metni standart girdiden alır, cevabı yazdırır | `ollama run llama3.2` kendi bilgisayarınızdaki bir modeli kullanır |
| **First rewrite** | Kısayola bastığınızda gelen ilk stil | En çok yapay zekâya yazıyorsanız **AI prompt** seçin |
| **Write in** | Sonucun dili. Metin başka bir dildeyse çevrilir | "Same as the original" hiç çevirmez, Grammar stili de çevirmez |
| **How to rewrite** | Normal, Shorter, Formal ve Friendlier için temel talimat | Kendi kurallarınızı ekleyin, örneğin "Ünlem işareti kullanma" |

**Save** değişiklikleri kaydeder. Ekrandaki metin aynı kalır, farkı görmek için **Retry**'a basın.
**Save and sign in** ayrıca seçilen yapay zekâ için girişi açar. **Cancel** hiçbir şeyi değiştirmez.

## Hangi abonelikler çalışır?

ChatGPT, Claude (ücretli planlar), Google AI (Gemini), Gemini Code Assist, GitHub Copilot ve Cursor. Her birine
üreticisinin kendi ücretsiz komut satırı aracıyla ulaşılır, kurulum bunu yüklemeyi önerir. Bunların dışında
kendi komutunuzu da kullanabilirsiniz, örneğin `ollama run llama3.2`.

Kullanım, planınızın limitlerinden düşer ve her üreticinin kendi koşulları geçerlidir.

## Gizlilik

Metniniz yalnızca seçtiğiniz yapay zekâya gider. WordUp'ın sunucusu yoktur, hiçbir veri toplamaz ve şifrenizi
görmez. Gizli metinlerde kullanmadan önce şirketinizin kurallarına bakın.

## Kaldırma

macOS ve Linux:

```
curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash -s uninstall
```

Windows:

```
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1))) uninstall
```

## Durum

macOS sürümü günlük kullanımda. Windows ve Linux sürümleri yeni, çalışmayan bir şey görürseniz lütfen bildirin.

[Kodun yapısı](docs/ARCHITECTURE.md)

WordUp'ın aynı adlı kelime öğrenme uygulamasıyla veya yapay zekâ üreticileriyle bir bağı yoktur.
