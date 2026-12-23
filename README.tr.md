# WordUp

*[English](README.md)*

Herhangi bir uygulamada metni seçin, kısayola basın, daha iyi halini küçük bir pencerede görün. WordUp zaten
sahip olduğunuz yapay zekâ aboneliğini kullanır, API anahtarı gerekmez.

![Linux'taki pencere](docs/popup.png)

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
| macOS | Ctrl + Option + Cmd + R veya sağ tık > Services > WordUp | Ctrl + Option + Cmd + C |
| Windows | Ctrl + Alt + Shift + R | Ctrl + Alt + Shift + C |
| Linux | Ctrl + Alt + R | Ctrl + Alt + C |

İlk kısayolun çalışmadığı uygulamalarda ikincisini kullanın. Yapay zekâ, model, dil ve stil penceredeki dişliden değişir.

Linux'ta kısayollar GNOME, Cinnamon ve Xfce'de otomatik ayarlanır. Diğer masaüstlerinde kurulum, klavye
ayarlarınıza ekleyeceğiniz iki komutu gösterir.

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
