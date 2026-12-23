# WordUp

*[English](README.md)*

Herhangi bir uygulamada metni seçin, kısayola basın, daha iyi halini küçük bir pencerede görün. WordUp zaten
sahip olduğunuz yapay zekâ aboneliğini kullanır, API anahtarı gerekmez.

<img src="docs/popup.png" width="520" alt="WordUp penceresi">

- **Yedi stil:** Normal, Shorter (kısa), Formal (resmî), Friendlier (samimi), Grammar (yalnızca dil bilgisi), AI prompt (kaba bir isteği yapay zekâ için net bir talimata çevirir) ve Natural (yapay zekânın yazdığı metni insan yazmış gibi doğal yapar)
- **Kendi stilleriniz:** talimatınızı bir adla kaydedin, kendi düğmesi olsun
- **Neyin değiştiğini gösterir:** yeni kelimeler vurgulanır, çıkarılanların üstü çizilir
- **Çeviri:** kendi dilinizde yazın, sonucu başka bir dilde alın
- **Yeniden deneme:** Retry farklı bir versiyon verir, oklar öncekileri geri getirir
- **Metniniz değişmez:** yeni halini siz yapıştırana veya Mac'te **Replace**'e basana kadar aynı kalır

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
**Güncellemek** için aynı komutu tekrar çalıştırın. Ayarlarınız korunur, yeni sürüm bilgisayarınızda çalışmıyorsa hiçbir
şey değişmez. Güncellemeden önceki sürüme dönmek için komutu `| bash -s rollback` ile bitirin. Windows'ta:

```
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1))) rollback
```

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
| Üstteki yapay zekâ ve dil | Başka bir yapay zekâya veya dile geçer, metni onunla yeniden yazar ve seçimi hatırlar |
| Normal, Shorter, Formal, Friendlier, Grammar, AI prompt, Natural | Orijinal metninizi o stille yeniden yazar. Renkli olan, ekrandaki stildir |
| Kendi stilleriniz | Aynısını sizin talimatınızla yapar. Diğer stillerden sonra gelir. Satıra sığmayanlar **More** altındadır |
| Original | Orijinal metni açar |
| Kalem | Orijinal metni değiştirir, yapay zekâ yeni bir versiyon yazar |
| Clean, Changes | **Clean** yeni metindir. Tıklayıp son düzeltmelerinizi yapabilirsiniz, yapay zekâ yeniden çalışmaz. **Changes** eklenen ve çıkarılan yerleri işaretler. Büyük ölçüde değişen cümleler bütün olarak gösterilir, önce eskisi, sonra yenisi. Siz değiştirmedikçe Grammar Changes ile, diğer stiller Clean ile açılır |
| Retry | Aynı stilde farklı bir versiyon verir |
| Oklar | Bütün versiyonlar arasında gezdirir |
| Replace | Yeni metni, seçtiğiniz metnin yerine koyar. Yalnızca Mac'te vardır ve [önce açmanız gerekir](#metni-doğrudan-değiştirme-mac) |
| Copy text | Temiz metni, yazdıklarınızla birlikte kopyalar ve pencereyi kapatır |
| Dişli | Ayarları açar |

<img src="docs/edit.png" width="520" alt="Orijinal metni düzenleme">

<img src="docs/changes.png" width="520" alt="İşaretlenmiş değişiklikler">

Bir düğmenin kısayolunu görmek için üzerine gelin. Esc, kopyalamadan kapatır.
Return kopyalar. Metnin içine yazarken Cmd + Return, Windows ve Linux'ta Ctrl + Enter kullanın.
Pencereyi kenarından çekip büyütebilirsiniz, boyutunu hatırlar.

### Stillere göre örnekler

Örnek metinlerdir, yapay zekânın cevabı farklı olabilir. Solda **Clean**, sağda aynı sonucun **Changes** görünümü var.

| Clean | Changes |
|---|---|
| **Normal**: net ve doğal, sizin üslubunuzla | |
| <img src="docs/styles/normal-off.png" width="400" alt="Normal, Clean"> | <img src="docs/styles/normal-on.png" width="400" alt="Normal, Changes"> |
| **Shorter**: aynı noktalar, daha az kelime | |
| <img src="docs/styles/shorter-off.png" width="400" alt="Shorter, Clean"> | <img src="docs/styles/shorter-on.png" width="400" alt="Shorter, Changes"> |
| **Formal**: daha resmî | |
| <img src="docs/styles/formal-off.png" width="400" alt="Formal, Clean"> | <img src="docs/styles/formal-on.png" width="400" alt="Formal, Changes"> |
| **Friendlier**: daha sıcak, ama işe uygun | |
| <img src="docs/styles/friendly-off.png" width="400" alt="Friendlier, Clean"> | <img src="docs/styles/friendly-on.png" width="400" alt="Friendlier, Changes"> |
| **Grammar**: yalnızca hataları düzeltir | |
| <img src="docs/styles/grammar-off.png" width="400" alt="Grammar, Clean"> | <img src="docs/styles/grammar-on.png" width="400" alt="Grammar, Changes"> |
| **AI prompt**: kaba bir isteği netleştirir | |
| <img src="docs/styles/prompt-off.png" width="400" alt="AI prompt, Clean"> | <img src="docs/styles/prompt-on.png" width="400" alt="AI prompt, Changes"> |
| **Natural**: yapay zekâ gibi değil, sade kelimelerle ve kalıp sözler olmadan | |
| <img src="docs/styles/natural-off.png" width="400" alt="Natural, Clean"> | <img src="docs/styles/natural-on.png" width="400" alt="Natural, Changes"> |

**Natural** metnin iyi okunması içindir. Yapay zekâ dedektörlerini atlatmak için yapılmadı. Talimatı görüş, hikâye veya hata eklemesini yasaklar.

**Çeviri:** iki dil karşılaştırılamadığı için **Changes** kapalıdır.

<img src="docs/styles/translate.png" width="400" alt="Türkçeden İngilizceye çeviri">

### Yapay zekâ hata yapabilir

Yeni metin bir ayrıntıyı değiştirebilir, bir şeyi atlayabilir veya yanlış bir şeyi kesinmiş gibi yazabilir. Göndermeden önce
okuyun. **Changes** farkları hızlıca gösterir. İsimlere, sayılara, tarihlere ve çevirilere özellikle dikkat edin.

## Ayarlar

<img src="docs/settings.png" width="480" alt="Ayarlar penceresi">

| Ayar | Ne yapar? | İpucu |
|---|---|---|
| **AI subscription** | Metninizi yazan yapay zekâ. "Not connected", aracı henüz kurulmamış demektir | Birini seçip **Save and sign in**'e basın |
| **Model** | O yapay zekânın hangi modelinin kullanılacağı. Her yapay zekâ kendi seçimini hatırlar | Default, kararı yapay zekâya bırakır. Küçük modeller çoğu zaman daha hızlıdır |
| **Your own command** | Yalnızca "Other" seçiliyse kullanılır. Komut metni standart girdiden alır, cevabı yazdırır | WordUp listesinde olmayan programlar için |
| **First rewrite** | Kısayola bastığınızda gelen ilk stil | En çok yapay zekâya yazıyorsanız **AI prompt** seçin |
| **Write in** | Sonucun dili. Metin başka bir dildeyse çevrilir | "Same as the original" hiç çevirmez, Grammar stili de çevirmez |
| **How to rewrite in** | Talimatlar. İlk seçenek Normal, Shorter, Formal, Friendlier ve Natural için ortaktır | Kendi kurallarınızı ekleyin, örneğin "Ünlem işareti kullanma" |
| **Show a Replace button** | Pencereye **Replace** düğmesini ekler. Yalnızca Mac'te | Bir izin gerekir, [aşağıya bakın](#metni-doğrudan-değiştirme-mac) |

**Save** değişiklikleri kaydeder. Ekrandaki metin aynı kalır, farkı görmek için **Retry**'a basın.
**Save and sign in** ayrıca seçilen yapay zekâ için girişi açar. **Cancel** hiçbir şeyi değiştirmez.

**Kendi stilinizi yapmak için** **How to rewrite in** altında **New style...** seçin, bir ad verin (örneğin "Yönetici özeti") ve
yapay zekânın ne yapacağını yazın. En fazla sekiz stil ekleyebilirsiniz. Kendi stiliniz ortak talimatın yerine geçer, bu yüzden
gereken her şeyi yazın. **First rewrite** olarak da seçilebilir.

## Metni doğrudan değiştirme (Mac)

**Replace** yeni metni eskisinin yerine koyar, yapıştırmanız gerekmez. Siz açana kadar kapalıdır:

1. Ayarlarda **Show a Replace button** kutusunu işaretleyip **Save**'e basın.
2. macOS bir izin ister. **Sistem Ayarları > Gizlilik ve Güvenlik > Erişilebilirlik** sayfasını açıp **WordUp Replace**'i etkinleştirin.
   Kenar çubuğundaki, VoiceOver ve Zoom'un olduğu **Erişilebilirlik** sayfası bu değildir.
3. Metni seçin, Ctrl + Option + Cmd + R'ye basın, sonra **Replace**'e veya Cmd + P'ye basın.

Bu komut doğru sayfayı açar:

```
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
```

- **Önce kontrol eder.** Aynı metin artık seçili değilse metninize dokunmaz. Yeni metni kopyalar ve nedenini söyler.
- **Geri almak için** o uygulamada Cmd + Z'ye basın.
- **Panonuzda** artık yeni metin olur, Copy text'te olduğu gibi.
- **Düğme yok mu?** Kopyalanan metin kısayolunda görünmez, çünkü o sırada seçili metin yoktur.
- **WordUp Replace listede yok mu?** Listenin altındaki **+** düğmesine, sonra Cmd + Shift + G'ye basın ve `~/.wordup/WordUp Replace.app` yazın.
- **Güncellemeden sonra yine mi izin istiyor?** Güncelleme WordUp'ın bu bölümünü değiştirdiyse olur. Yeniden etkinleştirin.

İş bilgisayarında şirketiniz bu izni engellemiş olabilir. Copy text izinsiz çalışır.

## Hangi abonelikler çalışır?

ChatGPT, Claude (ücretli planlar), Google AI (Gemini), Gemini Code Assist (şirket lisansı, önce [Node.js](https://nodejs.org) 20 veya üstü gerekir), GitHub Copilot, Cursor, Grok (SuperGrok,
X Premium+), Kimi ve Mistral (Vibe, eski adıyla Le Chat). Her birine üreticisinin kendi ücretsiz komut satırı aracıyla
ulaşılır, kurulum bunu yüklemeyi önerir. Bunların dışında kendi bilgisayarınızdaki bir modeli (aşağıya bakın) veya
kendi komutunuzu kullanabilirsiniz.

**DeepSeek**'in giriş yapılabilecek bir aboneliği yok. API'si kullandıkça ödenir ve anahtar ister, WordUp ise anahtarlarla
çalışmaz. Bunun yerine küçük açık modellerinden birini kendi bilgisayarınızda çalıştırabilirsiniz, örneğin `deepseek-r1:8b`.

Kullanım, planınızın limitlerinden düşer ve her üreticinin kendi koşulları geçerlidir.

## Kendi bilgisayarınızdaki bir modeli kullanma

Yerel model ücretsizdir, internetsiz çalışır ve metniniz bilgisayarınızdan çıkmaz. Sonuçlar genellikle büyük çevrimiçi
yapay zekâlar kadar iyi olmaz, hız da bilgisayarınıza bağlıdır. WordUp bunun için [Ollama](https://ollama.com) kullanır:
açık modelleri indirip çalıştıran ücretsiz bir uygulama.

1. Ayarlarda **Local model (Ollama)** seçip **Save and sign in**'e basın. Hesap gerekmez. Açılan terminal penceresi önce
   Ollama'yı kurmayı, sonra ilk modeli indirmeyi önerir.
2. **Retry**'a veya kısayolunuza basın. Model yükleneceği için ilk yazım yavaştır. Sonra 30 dakika hazır bekler.

Başka modeller denemek için terminalde indirin, sonra ayarlarda **Model** altından seçin:

```
ollama pull gemma4:12b
```

| Bilgisayarınızın belleği | Deneyin | İndirme |
|---|---|---|
| 8 GB | `qwen3.5:4b` | 3-4 GB |
| 16 GB | `gemma4` | 7-10 GB |
| 24 GB ve üzeri | `gemma4:12b` | 8 GB |

Kabaca, indirme boyutu belleğinizin yarısını geçmeyen bir model seçin. `ollama list` elinizdekileri gösterir,
`ollama rm <ad>` siler. WordUp adında "cloud" geçenleri listelemez, çünkü onlar Ollama'nın sunucularında çalışır.

**LM Studio veya llama.cpp gibi başka bir program mı?** **Other (your own command)** seçip metni standart girdiden okuyan ve
yalnızca cevabı yazdıran bir komut girin.

## Gizlilik

Metniniz yalnızca seçtiğiniz yapay zekâya gider. Yerel modelde bilgisayarınızdan çıkmaz. Grok ve Kimi araçları
bilgisayarınızda kendi geçmişlerini tutar (`~/.grok/sessions`, `~/.kimi-code`). WordUp'ın sunucusu yoktur, hiçbir veri toplamaz ve şifrenizi
görmez. Gizli metinlerde kullanmadan önce şirketinizin kurallarına bakın.

Yapay zekâlar kendi araçları olmadan çalışır, yani seçtiğiniz metin onlara dosyalarınızı okutamaz veya komut çalıştıramaz.
[Bir test](tests/ai-tools.sh) bunu her hafta ChatGPT, Claude, Gemini Code Assist, Grok, Kimi ve Mistral'in gerçek programlarıyla
dener. Antigravity, Copilot ve Cursor kendi güvenli ayarlarıyla başlatılır ama bu yolla denenemez. **Your own command** için böyle
bir sınır yoktur: bilgisayarınızda sizin yapabildiğiniz her şeyi yapabilir.

Mac'in Erişilebilirlik izni yalnızca **Replace** için kullanılır. Cmd + C ve Cmd + V tuşlarına, yalnızca siz Replace'e bastığınızda basar.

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
