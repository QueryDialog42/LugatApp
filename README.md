# Lügât

Osmanlı Türkçesi imlâ kılavuzu: Latin veya Osmanlıca harflerle arayın.

Lügât, kelimelerin yazılışını ve anlamını bulmanızı sağlar. Android uygulamasında bütün sözlük cihazın içindedir; internet bağlantısı gerekmez. Kurulum gerektirmeyen bir web sürümü de vardır.

## İndir

### [📱 Android için indir (APK)](https://github.com/QueryDialog42/LugatApp/releases/latest/download/lugat.apk)

Bu link her zaman en son sürümü indirir. Önceki sürümler [Releases](https://github.com/QueryDialog42/LugatApp/releases) sayfasındadır.

**Kurulum**

1. Linke telefonunuzdan dokunun ve `lugat.apk` dosyasını indirin.
2. İndirilen dosyayı açın. Telefon ilk seferde tarayıcıya ya da dosya yöneticisine "bilinmeyen uygulamaları yükleme" izni vermenizi isteyebilir.
3. Uygulama Play Store dışından geldiği için Google Play Protect bir uyarı gösterebilir. Uyarıdaki "Yine de yükle" seçeneğiyle devam edin.

Yeni bir sürümü kurmak için aynı linkten indirip açmanız yeterlidir; mevcut kurulum güncellenir.

iOS için uygulama yoktur.

## Web'de kullan

### [🌐 lugathome.pages.dev/app](https://lugathome.pages.dev/app/)

Kurulum gerekmez; adresi tarayıcınızda açmanız yeterlidir. Sözlük sayfa açılırken tarayıcıya indirildiği için ilk açılış birkaç dakika sürebilir. Arama tarayıcının içinde yapılır.

## GNOME masaüstünde kullan (Linux)

Lügât, GNOME Shell'in üst panelinde bir simge olarak da çalışır. Simgeye tıklayınca arama, Çeviri ve lisanslar açılır bir menüde gelir. Arama çevrimdışıdır. GNOME Shell 51 gerekir.

**Kurulum**

1. Eklentiyi [extensions.gnome.org](https://extensions.gnome.org)'da "Lügât" diye aratıp kurun. Eklentiyi bir uygulama üzerinden kurmak isterseniz Extension Manager'ı da kullanabilirsiniz.
2. extensions.gnome.org derlenmiş program kabul etmediği için sözlük verisi, onu okuyan yardımcı program ve Osmanlıca fontlar ayrı bir pakette gelir. Eklentide ilk aramayı yaptığınızda çıkan **İndir ve kur** düğmesine basın. Eklenti `lugat-helper-linux-x64.tar.gz` dosyasını (yaklaşık 13 MB) [Releases](https://github.com/QueryDialog42/LugatApp/releases/latest) sayfasından indirip `~/.local/share/lugat/` altına kurar ve hemen aramaya başlar. Root yetkisi gerekmez.

   Elle kurmak isterseniz dosyayı Releases sayfasından indirin, indirdiğiniz klasörde bir terminal açın ve şunu çalıştırın:

   ```sh
   tar xf lugat-helper-linux-x64.tar.gz && sh lugat-helper/install.sh
   ```

Yeni bir sürümde sözlüğü güncellemek için aynı komutu yeni dosyayla çalıştırın. Kaldırmak için eklentiyi kaldırıp `~/.local/share/lugat/` klasörünü silin.

## Gizlilik

Lügât reklam içermez, hesap istemez ve hiçbir kişisel veri toplamaz. Arama tamamen çevrimdışı çalışır. Uygulama yalnızca açılışta, yeni bir sürüm olup olmadığını öğrenmek için GitHub'a tek bir istek gönderir; bu istekte kişisel veri yoktur. Yeni sürüm varsa uygulama bunu bildirir. GNOME eklentisi internete yalnızca **İndir ve kur** düğmesine bastığınızda, sözlük paketini GitHub'dan indirmek için bağlanır.

Web sürümü sürüm kontrolü yapmaz ve yalnızca kendi dosyalarını lugathome.pages.dev'den yükler. Aradığınız kelimeler hiçbir sunucuya gönderilmez; ayarlar (tema, yazı tipi) yalnızca tarayıcınızda tutulur. Ayrıntılar [gizlilik politikasındadır](https://lugathome.pages.dev/privacy).

GNOME eklentisi hiçbir ağ isteği göndermez; aramalar bilgisayarınızdaki yardımcı programla yapılır. Ayar olarak yalnızca karanlık mod seçimi, GNOME'un kendi ayar sisteminde (GSettings) tutulur. Eklenti panoya yalnızca siz bir Osmanlıca yazıma ya da kurulum komutuna dokunduğunuzda veya Çeviri sonucuna uzun bastığınızda yazar; panoyu hiç okumaz.

## Kaynaklar ve lisanslar

Kaynakların ve lisansların tamamı [lugathome.pages.dev](https://lugathome.pages.dev) adresinde listelenmiştir.
