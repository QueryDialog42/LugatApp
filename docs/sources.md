# Lügat — Kaynak Araştırma Raporu (Faz 1, ara sürüm)

Tarih: 2026-12-04. Ben avukat değilim; lisans yorumları hukuki görüş değildir.

Etiketler:
- **ÖLÇÜLDÜ**: dosyayı indirip kendi komutumla saydım (`data/raw/` altında).
- **RAPORLANDI**: web sayfası/arama sonucundan okudum, kendim saymadım. Doğrulanmadı.
- **DOĞRULANMADI**: hafızadan veya dolaylı çıkarım.

## DURUM

Faz 1 ölçümleri tamamlandı (2026-12-04). Ölçüm betikleri: `tools/research/analyze1.py`, `analyze2.py`. Hâlâ ÖLÇÜLMEDİ olanlar sayfa sonundaki listede.

---

## 1. Wiktionary (İngilizce) — kaikki.org Ottoman Turkish

- URL: https://kaikki.org/dictionary/Ottoman%20Turkish/index.html
- İndirilen dosya: `data/raw/kaikki/ota.jsonl` (34.356.167 bayt)
- Alanlar: Arapça yazılı başlık (`word`), Latin transkripsiyon (`forms[].roman`, `tags: romanization`), sözcük türü, İngilizce `glosses`, etimoloji metni (İngilizce), çekim/alternatif formlar.
- **ÖLÇÜLDÜ**:
  - 10.016 JSONL satırı (satır = bir sözcük türü girdisi), 8.848 farklı başlık.
  - 9.931 satırda Arapça yazılı başlık, 9.945 satırda romanization formu, 8.637 satırda etimoloji metni, 10.014 satırda en az bir gloss.
  - Tür dağılımı (satır): noun 6.540, adj 1.169, name 855, verb 790, adv 214, character 120, suffix 76, pron 62, intj 54, num 35, postp 30, phrase 20.
  - Yaklaşık 8.709 satır "form-of olmayan" (kabaca lemma). Bu sayı benim kabaca filtremden çıktı, kesin lemma sayısı değil.
- RAPORLANDI (sayfa): en.wiktionary "Ottoman Turkish lemmas" kategorisi 8.663, lemma olmayan formlar 379. Kaikki sayfası 8.848 farklı sözcük diyor (benim ölçümümle uyuşuyor).
- Lisans: CC BY-SA ve GFDL (kaikki.org sayfası, RAPORLANDI). Atıf zorunlu, share-alike geçerli.
- Kritik sorun: **Anlamlar İngilizce.** Türkçe anlam gerekiyor, bu kaynak tek başına yetmez. Etimoloji metinleri de İngilizce.
  Örnek (ölçüldü): `آیا` girdisinde `tr: aya`, çekimler `ayayı`, `ayalar`, alternatif `آیه`.
- Kalite: aksan işaretleri (â, î, û) romanization alanında tutarlı mı bilmiyorum, ÖLÇÜLMEDİ. Yalnızca "kalem", "kitap", "klm" aramasında 2 eşleşme çıktı (grep sayımı, 1 satırlık sonuç değil, tam kontrol edilmedi).
- Karar: **KULLAN** (Arapça yazı + Latin için omurga). Anlamlar için Bölüm 2 ile birleştirilecek.
- 2026-12-05 kullanıcı kararı: Türkçe Vikisözlük'te karşılığı olmayan başlıklar da (8.389 girdi) DB'ye alındı.
  - Alınanlar: başlık, Arapça yazı, Latin çeviriyazı ve sözcük türü.
  - İngilizce anlamlar yalnızca gizli arama dizinine girer, hiçbir zaman gösterilmez.
  - 2026-12-05: Bu girişlerin bir kısmı Vikisözlük çeviri tablolarından Türkçe karşılık aldı (Bölüm 13). Anlamı olmayan girişlerde uygulama anlam yerine hiçbir şey yazmaz (kullanıcı kararı; önceki "Türkçe anlam yok" kaldırıldı).

## 2. Türkçe Vikisözlük — kaikki.org trwiktionary "Osmanlı Türkçesi"

- URL: https://kaikki.org/trwiktionary/Osmanl%C4%B1%20T%C3%BCrk%C3%A7esi/index.html
- İndirilen: `data/raw/kaikki_tr/ota_tr.jsonl` (4.870.758 bayt).
- **ÖLÇÜLDÜ**:
  - 8.464 satır, 8.238 farklı başlık. 8.235 satırda Arapça yazılı başlık, geri kalan ~229 satırda başlık Latin (ör. `nihan`), yani Arapça yazı yok.
  - 8.424 satırda gloss. Toplam 12.521 gloss, 8.432'sinde Türkçe harf var, anlamlar **Türkçe**.
  - Latin karşılık: `forms[].tags = ["transliteration"]` altında (örn. şirk, cüzdan). `romanization` etiketi ve `roman` alanı 0 satırda yok, yani İngilizce kaynaktan farklı yapı. Kaç satırda transliteration olduğunu ayrıca saymadım.
  - Etimoloji: `etymology_texts` 1.467 satırda, `etymology_links` 1.177.
  - Tür: noun 6.653, adj 1.286, adv 186, name 110, verb 110, character 36.
  - Örnek: `جزئدان` → cüzdan → "para çantası", "evrak çantası".
- Kalite: "Alfabesi düzeltilmesi gereken sözcükler" kategorisinde işaretli girdiler var (örn. `nihan`), Vikisözlük kendi içinde bunları sorunlu sayıyor. Filtrelenmeli veya işaretlenmeli.
- **Kesişim (ÖLÇÜLDÜ)**: Arapça yazılı başlıklar: İngilizce 8.763, Türkçe 8.011, ortak 1.536, birleşim 15.238. Yani iki kaynak büyük ölçüde farklı sözcükleri kapsıyor, birleşince yaklaşık 15 bin Arapça yazılı başlık.
- Lisans: CC BY-SA / GFDL (kaikki sayfası, RAPORLANDI). Atıf ve share-alike zorunlu.
- Karar: **KULLAN** (Türkçe anlam + Arapça yazı + Latin için ana kaynak).

## 3. Hugging Face — TurkOpenDataOrg/Ottoman2Turkish_dictionary

- URL: https://huggingface.co/datasets/TurkOpenDataOrg/Ottoman2Turkish_dictionary
- İndirilen: `data/raw/hf/data.jsonl` (5.326.294 bayt), `README.md`, `api.json`.
- Lisans etiketi: apache-2.0 (README ve API'de görüldü, ÖLÇÜLDÜ). Tartışmada MIT'ten Apache'ye geçildiği RAPORLANDI. Kaynak, yazar, atıf bilgisi README'de **yok**.
- Organizasyon "defunct" olarak RAPORLANDI. Son değişiklik 2026-02-08, oluşturma 2025-06-13 (api.json).
- **ÖLÇÜLDÜ**:
  - 15.761 satır (`wc -l`).
  - 10.057 satır "'X' kelimesinin anlamı nedir?" kalıbında, 9.964 farklı başlık (86 başlık birden fazla satırda, en çok 3).
  - Kalan 5.704 satır **ters yönde**: "Osmanlıca'da '<Türkçe anlam>' anlamına gelen kelime nedir?" → Osmanlıca sözcük. Bunlar aynı sözlük maddelerinin tersten dizilmiş hali görünüyor (ör. 'Ağustos.' → âb). Yeni içerik değil, ek sayım şişirmesi olur.
  - Arapça yazı yalnızca 10 satırda var, Latin başlıkta â î û işaretleri var.
  - İngilizce Vikisözlük Latin transkripsiyonlarıyla büyük harf farkı yok sayılarak ortak: 1.012 (9.343 romanization, 9.964 HF başlığı). Yani HF'nin büyük kısmı Vikisözlük'te olmayan sözcükler, bu yüzden değerli ama hak durumu kanıtlanamıyor.
  - Biçim: sohbet (system/user/assistant). Sistem istemi sabit. Sözcük Latin, anlam serbest metin ("1.su. 2.deniz. ...").
- **Köken kanıtı (çıkarım, kesin değil)**: Anlam metinlerinde Türkçe harfli OCR kırılmaları var: "yak ıcı", "Tanr ı", "yang ı", "yeti şmesine". Bu, basılı bir sözlüğün taranıp OCR edildiğini gösteriyor. Alfabetik sıra, â/û kullanımı ve "âb - ı âbistenî" gibi izafet maddeleri modern bir Osmanlıca-Türkçe sözlüğe benziyor. Hangi sözlük olduğunu **bilmiyorum** ve tahmin yürütmeyeceğim. Modern baskıların telif koruması sürebilir.
- Risk: Apache-2.0 etiketi, altta yatan sözlüğün hakkını devredemez. Kaynak belirsiz olduğu sürece hak zinciri kanıtlanamaz.
- Karar: **YALNIZCA PROTOTİP.** Son DB'ye, kaynağı kanıtlanmadan girmesin.
- 2026-12-05: Ayrı prototip DB kuruldu: `tools/pipeline/hf_build_prototype_db.py` → `data/build/lugat_hf_prototype.db`.
  - DB'nin meta tablosunda `prototype_only=true` yazar.
  - Üretim betiği `04_build_db.py`, `hf` kaynağını reddeder. Origin için araştırılacak: README'deki görsel (OTTOlm.png), repo commit geçmişi, HF tartışmaları.

## 4. Kâmûs-ı Türkî (Şemseddin Sâmî, 1899–1900)

- archive.org: https://archive.org/details/kamusitrki00emse (Toronto kütüphanesi nüshası)
- RAPORLANDI: 1899 yayın tarihi, Der Sa'adet İkdam Matbaası, 1.594 sayfa (archive.org), HathiTrust kaydı 1.574 sayfa diyor (RAPORLANDI, tutarsız). Formatlar: PDF, EPUB, hOCR, cOCR, düz metin. "No copyright page found" notu var.
- Telif: Yazar 1904'te öldü, 1899-1900 baskısı. Türkiye'de ölümden 70 yıl kuralıyla eser serbest (DOĞRULANMADI, genel kural). Bu tarama eski baskının kendisi. **Modern baskılar, çeviri yazılar ve sonradan Latinize edilmiş metinler yeni telif taşıyabilir**, onları kullanmayacağız.
- OCR: archive.org'un makine çıktısı Osmanlıca Arapça yazıyı iyi okumaz, kalite ÖLÇÜLMEDİ. Latin harfli çevriyazı yok. Tam OCR bu fazın kapsamı dışı, ayrı bir proje.
- **ÖLÇÜLDÜ (2026-12-04)**: archive.org'un hazır OCR metni (`data/raw/kamus/djvu.txt`, 365.312 satır, 3.189.305 bayt) kullanılamaz. Dosyada Arapça yazı karakteri **0 adet**; motor Arapça yazıyı Latin harf gürültüsü olarak okumuş (ör. "o NS da bi", "gah sal | e s)"). Sayfa 20000. satır civarı örnek alındı, tüm dosyada Arapça aralığı (U+0600–06FF) için eşleşme yok. Yani archive.org OCR'ı veri kaynağı değil.
- **OCR denemesi (ÖLÇÜLDÜ, 2026-12-04)**: EasyOCR 1.7.2 (`ar`+`fa` modelleri, CPU), archive.org sayfa n0300'den 1200x880 kesit. 30 kutu, ortalama güven 0,49, süre ~7,8 sn (model yükleme 1,7 sn). Okunabilen parçalar var ("بقال دکانی", "بقاللق", "بقال صنمت"), ama çoğu bozuk: "!4اژت", "دتا٠ ( ٠5 قج", "نق_ا لرا". Harekeler, noktalar, dipnot işaretleri ve satır içi Latin/sayı karışıyor. Tek kesit, tek sayfa; genelleme sınırlı.
  - Sonuç: genel amaçlı Arapça OCR ile sözlük kalitesinde veri çıkmaz. Her satır insan doğrulaması ister. Kâmûs-ı Türkî başlıkları ayrıca Latin çevriyazı taşımadığı için çıktı Latin transkripsiyon da vermez. Bu yol 100K hedefine ancak ayrı, uzun bir el emeği projesi olarak ulaşır.
  - İlk denemede 3007x4387'lik tam sayfa belleği tüketip çöktü (benim hatam); sonraki çalıştırma `systemd-run --user --scope -p MemoryMax=3G` ile sınırlandı.
- Gerçek OCR için Arapça yazıyı tanıyan bir motor gerekir. Bu makinede `tesseract` kurulu değil; `pdftoppm` ve ImageMagick var. Denemeden başarı oranı bilinmiyor (DOĞRULANMADI).
- Dolaylı kaynak: ottomanlexicons.com Kâmûs-ı Türkî'yi 29.881 sözcük olarak sunuyor (RAPORLANDI). Telif ve toplu indirme durumu belirsiz, aşağıda.
- Karar: **Aday (uzun vadeli)**. Tarama kamu malı olabilir ama ham halde kullanılamaz. Önce OCR fizibilitesi test edilmeli.

## 5. Redhouse "A Turkish and English Lexicon" (1890)

- URL: https://archive.org/details/redhouse-a-turkish-and-english-lexicon-1890
- RAPORLANDI: 1890, American Mission, İstanbul, 2.224 sayfa. Kamu malı olarak işaretli (archive.org, Wikimedia Commons, RAPORLANDI). Formatlar: PDF, hOCR, düz metin.
- Anlamlar İngilizce. Türkçe sözlük hedefi için doğrudan yararsız. Arapça yazı ve İngilizce karşılık içerir, yani Arapça yazılı başlık için yardımcı olabilir ama anlam çevirisi AI ile yapılamaz.
- LexiQamus 2015-2018 arası bunu yeniden dijitalleştirmiş (RAPORLANDI). O emek ayrıca telif doğurabilir, kullanılmayacak.
- Karar: **Reddet (anlam kaynağı olarak)**, başlık doğrulama için referans olarak not edildi.

## 6. ottomanlexicons.com / LexiQamus

- URL: https://www.ottomanlexicons.com/ , https://lexiqamus.com/lexiqamus
- RAPORLANDI: 1729-1928 arası sözlükler (Kamus-ı Türki, Lugat-ı Naci, Lehçe-i Osmani, Kamus-ı Fransevi, Yeni Türkçe Lugat, Kamus-ı Osmani, Redhouse İngilizce), 430.000'den fazla başlık, 158.000'den fazla sözcük. "Verilere ücretsiz ve sınırsız erişilebilir" ifadesi var.
- Sorun: Bu **kullanım izni** yazısı, **yeniden dağıtım lisansı** değil. Toplu indirme yok görünüyor. Siteyi kazımak (scrape) lisanssız veri çekmek olur.
- Karar: **Kullanma.** Telife bağlı bilgi için site sahibinden yazılı izin gerekir. İstersen e-posta taslağı hazırlayabilirim.

## 7. LATOC — Latin-transliterated Ottoman Turkish Corpus

- URL: https://zenodo.org/records/19445113 (v5, 2026-04-07). Yazar Enes Yılandiloğlu (Helsinki).
- RAPORLANDI: CC BY 4.0, 13.252.350 sözcük, 143 eser. Zenodo yalnızca betik, metadata ve yardımcı dosyaları veriyor, kaynak PDF'ler telifli olduğu için metinleri **dağıtmıyor**. Kullanıcı PDF'leri kendisi indirip kendi bilgisayarında dönüştürüyor.
- Anlamı: Frekans listesini üretmek için PDF'leri indirip betiği çalıştırmak gerekir. Çıkan sayımların (kelime → sıklık) türev veri olarak dağıtılıp dağıtılamayacağı belirsiz. Kaynak PDF'lerin telif durumu eserden esere değişir. Bu bir hukuki risk, ben karar veremem.
- Karar: **Yalnızca iç ranking için denenebilir**, çıktı dağıtımı için ayrıca netleştirme gerekir.

## 8. UD Osmanlı Türkçesi treebank'leri (DUDU ve BOUN)

Her ikisi de `data/raw/` altında indirildi. Lisans `LICENSE.txt` ve README meta verisinden okundu (ÖLÇÜLDÜ): CC BY-SA 4.0, "Data available since: UD v2.14", "Includes text: yes".

### 8a. UD_Ottoman_Turkish-DUDU

- URL: https://github.com/UniversalDependencies/UD_Ottoman_Turkish-DUDU
- Yer: `data/raw/ud_ota_dudu/` (train, dev, test `.conllu`).
- Hazırlayan: Enes Yılandiloğlu (README). Yazım: Osmanlı Türkçesi transkripsiyon alfabesi (Latin).
- **ÖLÇÜLDÜ** (`# sent_id` ve tam sayılı token satırları sayıldı):
  - train: 1.393 cümle, 13.522 token
  - dev: 158 cümle, 1.481 token
  - test: 1.001 cümle, 10.007 token
  - Toplam 2.552 cümle. README 2.246 cümle diyor; fark ölçüldü ama nedeni araştırılmadı.

### 8b. UD_Ottoman_Turkish-BOUN

- URL: https://github.com/UniversalDependencies/UD_Ottoman_Turkish-BOUN
- Yer: `data/raw/ud_ota_boun/` (train, test `.conllu`).
- Hazırlayanlar: Şaziye Betül Özateş, Tarık Emre Tıraş, Efe Eren Genç (Boğaziçi), Esma Fatıma Bilgin Taşdemir (Medeniyet). Atıf: Özateş vd., LAW-XVIII 2024, https://aclanthology.org/2024.law-1.18
- Metinler 1900–1928 arası edebiyat (README). Arapça yazı içerir.
- **ÖLÇÜLDÜ**:
  - train: 114 cümle, 1.997 token
  - test: 400 cümle, 6.854 token
  - Toplam 514 cümle. README'deki 514 ile aynı.

### Kullanım ve karar

- Yalnızca test ve değerlendirme:
  - `packages/lugat_core/tool/ud_suffix_stats.dart`: BOUN'dan Arapça ek yazımlarını çıkarır.
  - `packages/lugat_core/tool/ud_eval.dart`: iki treebank üzerinde kök bulma oranını ölçer.
- DB'ye ve uygulamaya hiçbir veri girmez, bu yüzden share-alike DB'ye bulaşmaz.
- Dikkat: `ud_suffix_stats.dart` çıktısındaki ek yazımları kod içindeki ek tablolarına aktarıldı. Bu, olgu düzeyinde bir dil bilgisi gözlemi (ek yazımı), metin kopyası değil. Ben avukat değilim, bu bir değerlendirme.
- Karar: **Yalnızca test/değerlendirme için kullan.**

## 9. TDK Güncel Türkçe Sözlük ve diğer TDK eserleri

- RAPORLANDI (tdk.gov.tr SSS, 2019): TDK, Güncel Türkçe Sözlük ve diğer eserlerinin veri tabanlarını paylaşmıyor. Açık veri lisansı yok. Resmî, belgelenmiş API yok. sozluk.gov.tr uç noktaları sitenin kendi arayüzü içindir.
- Derleme/Tarama Sözlüğü: TDK yayını, açık lisans bulamadım. Tarama Sözlüğü'nün archive.org'da metni var (RAPORLANDI), ama kamu malı olduğu doğrulanmadı.
- Karar: **Reddet** (kazıma, dağıtım yok). Köklerin doğrulanması için açık alternatif aşağıda.

## 10. Modern Türkçe açık alternatifler (kök doğrulama için)

- Zemberek-NLP `master-dictionary.dict` (https://github.com/ahmetaa/zemberek-nlp): indirildi (`data/raw/zemberek/`), **ÖLÇÜLDÜ**: 29.245 yorum dışı satır. LICENSE dosyası indirildi: Apache License 2.0, "Copyright 2018 Ahmet A. Akın, Mehmet D. Akın". Atıf ve lisans metni gerekir.
  - Kök işaretleri suffix stripper için çok değerli: `ağız [A:LastVowelDrop]`, `hâl [A:InverseHarmony]`, `saat [A:InverseHarmony, NoVoicing]`. Yani ünlü düşmesi, ters uyum ve yumuşama istisnaları listede etiketli.
  - Örnek denemeler: kalem, kitap, kelime, kilim, kelâm var. `kelam` aksansız yok (aksan katlaması gerektiğinin kanıtı).
  - Bu, modern Türkçe kökleri içerir, Osmanlıca değil. Yalnızca Faz 3'te kök doğrulama/test için, DB'ye başlık olarak girmez.
  - Not: Zemberek sözlüğünün altındaki kelime listesinin kendi kaynağı (TDK'dan türemiş olabilir) bu fazda araştırılmadı, DOĞRULANMADI. DB'ye girmediği için risk düşük, ama gömülü kök listesi olarak uygulamayla dağıtılacaksa ayrıca bakılmalı.
- hunspell-tr (tdd-ai): README indirildi, içinde lisans satırı bulamadım. Lisansı (arama sonucu: MPL 2.0) DOĞRULANMADI. Kullanılmadı.
- trnlp: GPL-3.0 (RAPORLANDI), kullanmayacağız.
- Derleme/Tarama Sözlüğü ve TDK: Bölüm 9 (reddet).

## 11. Diğer bulunanlar

- OpenITI OCR_GS_Data: CC BY-NC-SA 4.0. **Ticari olmayan** koşulu var, DB'ye girmez. Yalnızca OCR eğitimi/test için olabilir.
- Kaggle `agmmnn/lugatim-dump`: Kubbealtı Lugatı dökümü. Kubbealtı telifli bir sözlük (DOĞRULANMADI ama çok olası). **Reddet.**
- OTA-BOUN treebank: Bölüm 8b'ye taşındı (CC BY-SA 4.0, ölçüldü).
- Ottoman Text Corpus: test için aday, lisansı ölçülmedi.
- Lehçet'ül-Lügat (1801), Wikimedia Commons PDF: kamu malı olabilir, OCR gerekir.
- Kâmûs-ı Fransevî, Lehçe-i Osmânî archive.org nüshaları: bulundu, sayfa ve telif durumu ölçülmedi.

## 12. Arşiv taraması (2026-12-05) — yeni adaylar

Amaç: arkaik/az kullanılan Osmanlıca başlıkların Arap harfli yazılışını çoğaltmak. Her aday indirilip ölçüldü; lisansı belirsiz olanlar elendi.

| Aday | Lisans | Ölçüm | Karar |
| :--- | :--- | :--- | :--- |
| Anadil.org Osmanlıca–Türkçe Kelime Listesi (66.109 çift; HF `Anadilorg/Anadil_Ottoman_Wordlist` 90.745 satır) | Site: "Tüm Hakları Saklıdır"; HF'de lisans alanı yok | 28.060 tekil `ota` satırı, çoğu Latin okunuş | **Reddet** (lisans yok) |
| PanLex | CC BY-NC-SA 4.0 | — | **Reddet** (ticari olmayan koşulu) |
| Wikidata Lexemes, `ota` (Q36730) | CC0 | 0 lexeme | Boş |
| archive.org Redhouse 1890 (PD Mark 1.0) | Kamu malı | `djvu.txt` 3.769.238 karakter, Arapça karakter **0** | **Reddet** (OCR Arapça yazıyı hiç vermiyor) |
| archive.org Kâmûs-ı Türkî, Lugat-ı Vankulu | Kamu malı | Aynı OCR sorunu (Kâmûs daha önce ölçüldü) | **Reddet** |
| tr.wikisource Osmanlıca metinler | Kamu malı / CC BY-SA | Sözlük metni yok; "Osmanlıca şiirler" 2 sayfa | **Reddet** (sözlük değil) |
| HF `OttomanNLP/Akis-Ottoman-Dataset` | Apache-2.0 | 8.036 satır; datasets-server metin ucu yok; arşiv 1,17 GB | Alınmadı (erişim/maliyet) |
| HF `OttomanNLP/CHURRO-Ottoman-Turkish-Subset` | CC BY 4.0 | 237 sayfa, 204.248 karakter, 38.537 token, 8.222 tekil | **Kabul** |
| GitHub `osmanlica` sözlük repoları (`Enes3868/Osmanlica`, `stzkn33-spec/...`, `onguc/...`) | Lisanssız veya Wiktionary türevi | En büyüğü ~820 kelime, veri Vikisözlük | **Reddet** |
| `MiracLight/bengu-sozluk` | MIT (kod) | Kaynak tablosu Vikisözlük/Vikikaynak/Redhouse; Devellioğlu yalnız başlık, Kanar telifli | Yeni veri yok |
| `osmanlica/osmanlica.github.io` `words.js` | Kamu malı sözlükler (derleme lisanssız) | 123.397 satır, 76.071 tekil (Arapça, Latin) çifti | **Kabul** |
| `m4lcolmy/osmanlica-imla` `imlakilavuzu3.db` | Lisans dosyası yok ("free open-source" iddiası) | 110.504 satır, hepsinde Latin + Arapça + etimoloji etiketi | **Reddet** (lisans yok) |
| `0xdolan/Ottoman_Dictionary` | Yok | `osmanlicasozlukler.com` kazıması, 2,4 MB MDX | **Reddet** (telifli site) |
| Kaggle `agmmnn/luggat-database`, `agmmnn/lugatim-dump` | Unknown | luggat.com / Kubbealtı dökümü | **Reddet** |
| Kaggle `anadilorg/anadil-ottoman-wordlist` | Kaggle: CC BY 4.0; site: "Tüm Hakları Saklıdır" | Çelişkili | **Beklemede** (lisans çelişkisi) |
| `apertium/apertium-ota` | GPL-3.0 | 4 KB lexc, 661 B dix | **Reddet** (GPL DB'ye bulaşır) |
| az.wiktionary "Osmanlı dilindəki sözlər" | CC BY-SA 4.0 | 86 madde, Arapça + Latin + Azerice anlam | Küçük, alınmadı |
| HF `XyperAI/Ottoman-Dataset` | CC BY-SA 4.0 | 1–10 bin soru-cevap, Latin harfli | Sözlük değil |

### osmanlica.github.io indeksi

- `tools/research/fetch_osmanlica_index.py` → `data/raw/osmanlica_index/words.js` (13.152.297 bayt, sha256 `be6b2e13…`).
- `tools/pipeline/02b_osmanlica_index.py` → `data/staging/osmanlica_index.jsonl`, sonra `merged.jsonl`'e ekler (idempotent: `source == osmanlica_index` satırları önce düşürülür).
- Kaynaklar: Kâmûs-ı Türkî (1899-1900), Kâmûs-ı Osmânî (1889-1890), Kâmûsü'l-A'lâm (1889-1898), Lugat-ı Remzi (1888), İngilizce-Osmanlıca lügat. Hepsi kamu malı.
- Tekilleştirme `lugat_core` anahtarlarıyla yapılır (`bin/keys.dart --batch`), Python'da normalizasyon yok.
- Sonuç: 56.319 yeni giriş; 19.752 çift zaten kapsanmış olduğu için atlandı. DB 16.763 → 73.082 giriş.
- Bozuk yazılışlar (2026-12-05): kaynakta 890 satırın Arapça yazılışında Latin harf ya da harf yanında rakam var (`كلمh` = kelime, `بوw` = boğ, `استغاث١`). Harfler sabit bir kod değil (`w` hem ع hem غ, `c` hem ج hem چ), tahminle onarılamaz; bu satırlar atlanır (`skipped_latin_in_arabic`). Kural `lugat_db.is_broken_arabic`; `04_build_db.py` böyle bir alan kalırsa durur. Yeni sonuç: 55.452 yeni giriş, 19.744 kapsanmış; DB 72.212 giriş.
- Bu girişlerde anlam yok (`no_turkish_meaning`, `index_headword`, `needs_human_verification`); yalnızca yazılış gösterilir; anlam satırı yoktur.

---

### CHURRO entegrasyonu

- `tools/research/fetch_churro.py` → `data/raw/churro/churro_ota.jsonl` (237 satır).
- `tools/pipeline/02a_corpus.py` → `data/staging/corpus_forms.jsonl`, `data/staging/corpus_candidates.jsonl`.
- Kural: bir token yalnızca **tek kök adayı** veriyorsa ve o kök korpusta **tek başına** geçiyorsa forma bağlanır. Böylece `قلم → قل` gibi yanlış bağlanmalar elenir.
- Sonuç: 497 kök, 1.930 form. DB'de `corpus_forms` 3.270 satır (homograflar formu çoğaltıyor), 757 giriş, `arabic_corpus` 1.705 anahtar.
- `arabic_corpus` anahtarı, korpustaki yazımla aranan bir kelimenin köke ulaşmasını sağlar; 1.705 anahtarın bir kısmı `arabic_root` ile erişilemeyen yazımlardır.
- 144 aday başlık (`corpus_candidates.jsonl`) DB'ye **girmedi**: örneklemde yaklaşık yarısı özel ad, OCR hatası veya çekimli biçim. İnsan doğrulaması bekliyor.

---

## 13. Vikisözlük çeviri tabloları (2026-12-05) — EN-only girişlere Türkçe karşılık

Amaç: yalnızca İngilizce anlamı olan 8.389 EN-only girişe (Bölüm 1) Türkçe anlam vermek. Kullanıcı kararı: yapay zekâ çevirisi yok; en.wiktionary ve tr.wiktionary'nin en↔tr çeviri tabloları birbirine indekslenir.

- Lisans: CC BY-SA 4.0 / GFDL (kaikki.org sayfaları, RAPORLANDI). Mevcut DB lisansıyla aynı; atıf lisans ekranında.
- `tools/research/fetch_wikt_translations.py` iki kaikki çıkarımını akışla okur, tamamını saklamaz (**ÖLÇÜLDÜ**, sha256 `data/raw/wikt_pivot/fetch.log.json`'da):
  - en.wiktionary English: 3.431.211.190 bayt, 1.499.161 satır → Türkçe çevirisi olan 28.997 satır (50.969 çeviri) → `data/raw/wikt_pivot/en_tr.jsonl`.
  - tr.wiktionary Türkçe: 334.752.130 bayt, 323.796 satır → İngilizce çevirisi olan 15.515 satır (21.460 çeviri) → `data/raw/wikt_pivot/tr_en.jsonl`.
- `tools/research/measure_en_pivot.py` kapsamı ölçer. Gevşek kural 4.860 giriş kapsadı ama anlamlar arası yanlış seçimler yaptı (semere "crop" → kursak, hâl "state" → devlet). Kullanıcı katı kuralı seçti.
- Katı kural (`tools/pipeline/02c_en_pivot.py`), her İngilizce anlam için:
  - Baş terimler: ilk `,` `;` öncesi kısa parçalar, parantez içi atılır; bir tanım başlayınca (a, an, the, any …) durur; fiillerde `to ` atılır. Sözcük türü eşleşmeli.
  - Kabul: (1) terimin Türkçe çevirileri tek anlam grubunda ve tr→en indeksi bir kısmını doğruluyor; ya da İngilizce kelimenin tek anlamı var; (2) çeviri tablosunda tam bir anlam notu gloss metniyle örtüşüyor; (3) en az iki eş anlamlı terim aynı Türkçe kelimeye çıkıyor. Aksi halde atlanır; tahmin yok.
  - Form-of/alt-of anlamlar çevrilmez; `bkz. <Arapça yazılış>` olur (kaikki `extra` alanı İngilizce olduğu için alınmaz).
- **ÖLÇÜLDÜ** (`data/staging/en_pivot.log.json`): 11.654 İngilizce anlamdan 4.367'si kabul edildi (3.123 belirsiz, 2.427 çevirisiz, 1.737 baş terimsiz). 3.479 giriş 4.283 Türkçe anlam aldı; 1.136 giriş `bkz.` aldı (Arapça olmayan hedefler düşürülür: `ـی`, `ٔ` ve `اركك` için İngilizce metin, `سل` için `flood`); 3.816 giriş değişmedi (ör. `kalem`: pen/pencil/reed belirsiz).
- Kalite: 50 girişlik örnekte 2–3 yanlış seçim görüldü (iğne "style" → biçem/üslup, dalgınlık "abstraction" → soyutlama). Bu yüzden her eşlenmiş anlam `en-pivot` etiketi ve `needs_human_verification` bayrağı taşır; uygulama altına `Vikisözlük çevirisinden eşlendi, doğrulanmadı` yazar. Kanıt (İngilizce anlam, kural, kaynak satırları) `data/staging/en_pivot.jsonl`'da; bu dosya yalnızca doğrulama içindir.
- Sıralama (kullanıcı kararı): eşlenmiş anlamlar "Türkçe anlamı olan önce" kuralında sayılmaz.
- Karar: **KULLAN** (yalnızca EN-only girişler için, doğrulanmadı işaretiyle).

---

## Ön değerlendirme

1. **Gerçekçi omurga**: İngilizce + Türkçe Vikisözlük (CC BY-SA). İkisi birleşince Arapça yazı + Latin + (Türkçe vikisözlükten) Türkçe anlam gelir. Ham sayı: yaklaşık 8-9 bin başlık. Bu 100.000'e uzak.
2. **Büyüme yolu**: Kamu malı taramaların OCR'ı. Zor, emek ister, kalitesi bilinmiyor. AI'ın içerik üretmesi yasak olduğu için yalnızca OCR sonrası düzeltmede yardımcı olabilir.
3. **Hızlı kazanım gibi görünen kaynaklar** (HF veri seti, ottomanlexicons.com, Kubbealtı, TDK) hak zinciri belirsiz veya yasak. Prototipte HF veri setini kullanabiliriz, yayında hayır.
4. Lisans etkisi: CC BY-SA kaynak kullanırsak DB (türev veri) CC BY-SA olur. Uygulama kodu ayrı lisansta kalabilir, ama DB'yi uygulamayla paketlemek "toplu çalışma" mı "uyarlama" mı sorusu hukuki yorum gerektirir. Önerim DB'yi ayrı lisanslı veri olarak sunmak ve atıf ekranı koymak.
5. Noto Naskh Arabic: SIL OFL 1.1, yazı tipini gömmek serbest, adını koruyup lisans metnini eklemek gerekir.

## Hâlâ ÖLÇÜLMEDİ

- Kâmûs-ı Türkî sayfa OCR kalite denemesi (Arapça yazı OCR'ı için araç da gerekir, ayrı karar).
- Zemberek sözlüğünün altta yatan kaynağı, hunspell-tr lisansı.
- LATOC frekans listesi çıkarmanın hukuki sınırı.
- Kâmûs-ı Fransevî, Lehçe-i Osmânî nüshalarının sayfa sayısı ve telif durumu.
- Türkçe Vikisözlük'te kaç satırda `transliteration` var, "alfabesi düzeltilmesi gereken" kategorisinde kaç satır var.
