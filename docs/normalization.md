# Normalizasyon Kuralları

Bu belge `packages/lugat_core` paketindeki normalizasyon ve "ünsüz iskeleti" (skeleton) kurallarının tam listesidir. Amaç: aynı Osmanlıca sözcüğün farklı yazımlarını (Arapça yazı, Latin transkripsiyon, hatalı OCR) tek bir anahtara indirmek.

Üç anahtar ailesi vardır:

- **Arapça anahtarlar**: `normalizeArabicLoose`, `normalizeArabicStrict`, `arabicSkeleton`
- **Latin anahtarları**: `latinAccentKey`, `latinAsciiKey`, `latinSkeleton`
- **İskelet**: `Skeleton(full, lean)` — tam ve yalın ünsüz dizisi

"Yargı kararı" işareti, kaynakların farklı yazdığı ve bizim bilinçli olarak tek biçime indirdiğimiz durumları gösterir.

## 1. Arapça normalizasyon — uygulama sırası

Kurallar bu sırayla uygulanır: sunum biçimleri → silme → rakamlar → harf birleştirme → (yalnızca loose) ek birleştirme → boşluk sadeleştirme.

### 1.1 Sunum biçimleri (A)

U+FB50–U+FDFF ve U+FE70–U+FEFF aralığındaki her kod noktası için NFKC ayrıştırması yapılır; sonucu kendisinden farklı olan ve tamamı Arapça bloğunda (U+0600–U+06FF) kalan eşlemeler `lib/src/presentation_forms.g.dart` dosyasına yazılır (715 girdi). Tablo `tool/gen_presentation_forms.py` ile üretilir.

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| U+FE8D (ﻍ biçimi) | U+0627 | Sunum biçimi tek harfe indirilir |
| U+FEFB (ﻻ) | U+0644 U+0627 | Bitişik lam-elif iki harfe açılır |
| U+FEDB (ﻛ) | U+0643 | Sunum biçimi tek harfe indirilir |

### 1.2 Silinen karakterler (B)

| Kod noktası | Ad | Gerekçe |
| --- | --- | --- |
| U+200B, U+200C, U+200D | sıfır genişlikli boşluk, ZWNJ, ZWJ | Görünmez, anlam taşımaz |
| U+200E, U+200F, U+202A–U+202E, U+2066–U+2069 | yön denetim karakterleri | Yalnızca görüntüleme içindir |
| U+00AD | yumuşak tire | Görünmez |
| U+FEFF | BOM | Görünmez |
| U+0640 | tatweel (كـتـاب) | Yalnızca genişletme dolgusu |
| U+064B–U+065F | harekeler, şedde U+0651, sükûn U+0652, U+0654, U+0655 | Kısa ünlüler ve ikizleme anahtara girmez |
| U+0670 | üst elif | Hareke sayılır |
| U+06D6–U+06ED | Kur'an durakları ve küçük harfler | Anahtar dışı süsleme |

### 1.3 Rakamlar (C)

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| U+0660–U+0669 | `0`–`9` | Arapça-Hint rakamları ASCII'ye |
| U+06F0–U+06F9 | `0`–`9` | Farsça rakamlar ASCII'ye |

### 1.4 Harf birleştirme — hem loose hem strict (D)

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| U+064A, U+0649, U+06CC, U+06D2, U+06D3 | U+06CC | **Yargı kararı**: ye birleştirmesi — elif-maksura, Farsça ye, ye-beri hepsi tek ye |
| U+0629, U+06C0, U+06C1, U+06BE, U+06D5 | U+0647 | **Yargı kararı**: te-marbuta ve he çeşitleri tek he; kelime sonu e sesi ayrı harf sayılmaz |
| U+0671 | U+0627 | Elif-vasla elif sayılır |
| U+0643, U+06AA | U+06A9 | **Yargı kararı**: kef birleştirmesi — Arap kefi ve keheh tek harf |

### 1.5 Yalnızca loose modda ek kurallar (E)

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| U+06AF, U+06AD, U+0763, U+06B0–U+06B4 | U+06A9 | **Yargı kararı**: gaf/nef ailesi kefle birleşir; arama sırasında گ/ڭ/ك ayrımı yapılmaz |
| U+0622, U+0623, U+0625 | U+0627 | **Yargı kararı**: elif üzerindeki medde/hamza atılır |
| U+0621, U+0626, U+0624, U+0678, U+0674 | silinir | **Yargı kararı**: hamza silinir — tek başına hamza ve hamza taşıyan ye/vav anahtara girmez |

### 1.6 Strict mod (F)

Strict modda yalnızca A–D adımları uygulanır. U+06AF, U+06AD, U+0622, U+0623, U+0625, U+0621, U+0626, U+0624 olduğu gibi kalır. Böylece `گل` ile `كل` strict modda ayrışır, loose modda birleşir.

### 1.7 Boşluk (G)

Her iki modda da ardışık boşluk dizileri tek ASCII boşluğa iner, baştaki ve sondaki boşluk atılır. Arapça olmayan karakterler (Latin harfleri, noktalama) olduğu gibi geçer.

## 2. Latin normalizasyon

### 2.1 `latinAccentKey` adımları

1. Ayrışmış çiftler önceden birleştirilir.
2. Türkçeye duyarlı küçük harfe çevirme.
3. Transkripsiyon harfleri eşlenir.
4. Gürültü silinir.

**Adım 1 — ön birleştirme**

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| c + U+0327 / C + U+0327 | ç / Ç | Ayrışmış girdi tek kod noktasına iner |
| s + U+0327 / S + U+0327 | ş / Ş | aynı |
| o + U+0308 / O + U+0308 | ö / Ö | aynı |
| u + U+0308 / U + U+0308 | ü / Ü | aynı |
| g + U+0306 / G + U+0306 | ğ / Ğ | aynı |

**Adım 2 — küçük harf**

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| `İ` (U+0130) | `i` | Türkçe kuralı; Dart'ın `toLowerCase`'i bunu `i̇` yapar |
| `I` (U+0049) | `ı` | Türkçe kuralı; Dart `I` harfini `i` yapar, bu yüzden elle eşlenir |
| `Ç Ş Ğ Ö Ü` | `ç ş ğ ö ü` | Türkçe küçük harf |
| diğer harfler | ASCII küçük harf | Standart küçültme |

**Adım 3 — eşleme**

| Girdi | Çıktı | Gerekçe |
| --- | --- | --- |
| â, ā | a | Uzun/kapalı a ayrımı anahtara girmez |
| ê, ē, é, è | e | aynı |
| î, ī | i | aynı |
| ô, ō | o | aynı |
| û, ū | u | aynı |
| ṣ | s | IJMES ünsüzü |
| ṭ | t | IJMES ünsüzü |
| ḥ | h | IJMES ünsüzü |
| ẓ, ż, ẕ, ḏ | z | IJMES ünsüzü; peltek z ve zel tek z |
| ṯ | s | IJMES ünsüzü; peltek s |
| ḳ, ḱ | k | IJMES ünsüzü |
| ġ | ğ | **Yargı kararı**: gayın Türkçe yumuşak g sayılır |
| ŋ | ng | **Yargı kararı**: geniz n'si iki harfe açılır |
| ñ, ṅ | n | Damak n'si düz n'ye iner |

**Adım 4 — silme**

| Silinen | Gerekçe |
| --- | --- |
| U+0300–U+036F birleşik işaretleri | Kalan tüm aksanlar atılır |
| U+00AD | Görünmez |
| `' ’ ‘ ʼ ʻ ʿ ʾ ˁ ˀ \`` | Kesme işaretleri atılır: `ab-ı` ile `abı` aynı anahtara düşer |
| `-`, U+2010–U+2015 | Tire çeşitleri atılır |
| ASCII boşluk ve diğer boşluklar | Anahtar boşluksuzdur |
| Harf ve rakam olmayan her karakter (`. , ; : ( ) ? !` vb.) | Noktalama anahtara girmez; rakamlar korunur |
| Arapça yazı harfleri (U+0600–U+06FF, U+0750–U+077F, U+FB50–U+FDFF, U+FE70–U+FEFF) | Kaynak satırlarda karışık yazı olabiliyor |

Sonuç `ç ş ğ ö ü ı` harflerini korur. `latinAsciiKey` bunun üzerine ç→c, ş→s, ğ→g, ö→o, ü→u, ı→i uygular.

Örnek: `Lâzım` → accent `lazım`, ascii `lazim`; `lazim` → ascii `lazim`. İkisi de ascii anahtarda buluşur.

## 3. İskelet kuralları

### 3.1 Latin iskeleti

Girdi `latinAccentKey` çıktısıdır.

| Kural | `full` | `lean` | Gerekçe |
| --- | --- | --- | --- |
| a e ı i o ö u ü | atılır | atılır | Ünlüler iskelete girmez |
| q | k | k | **Yargı kararı**: q → k |
| w | v | atılır | **Yargı kararı**: w → v, sonra lean'de v düşer |
| x | ks | ks | **Yargı kararı**: x → ks |
| ç | c | c | Sadeleştirme |
| ş | s | s | Sadeleştirme |
| j | j | j | Korunur |
| ğ | g | atılır | **Yargı kararı**: full'de g, lean'de düşer |
| v, y, h | korunur | atılır | **Yargı kararı**: lean'de v/y/h düşer |
| diğer ünsüzler | korunur | korunur | — |
| rakamlar | atılır | atılır | İskelet harf dizisidir |

Sonra her varyantta ardışık aynı harfler tek harfe iner (ikiz ünsüz sadeleşmesi).

Örnekler: `kalem`, `kelam`, `kelâm`, `kilim`, `kelime`, `kâlem` → `klm`/`klm`; `kitap` → `ktp`; `kitab` → `ktb`; `ağız` → `gz`/`z`; `sabah` → `sbh`/`sb`; `şeyh` → `syh`/`s`; `hâl` → `hl`/`l`.

### 3.2 Arapça iskeleti

Girdi `normalizeArabicLoose` çıktısıdır; yalnızca Arapça yazı harfleri (U+0621–U+064A, U+066E–U+06FF) tutulur, boşluk/rakam/noktalama atılır.

| Kural | `full` | `lean` | Gerekçe |
| --- | --- | --- | --- |
| elif U+0627 | atılır | atılır | Uzun a iskelete girmez; loose modda tüm elif çeşitleri zaten U+0627 oldu |
| vav U+0648 | korunur | atılır | **Yargı kararı**: lean'de vav düşer |
| ye U+06CC | korunur | atılır | **Yargı kararı**: lean'de ye düşer |
| he U+0647 | korunur | atılır | **Yargı kararı**: lean'de he düşer |
| ayın U+0639 | korunur | atılır | **Yargı kararı**: lean'de ayın düşer |
| diğer harfler | korunur | korunur | — |

Sonra her varyantta ardışık aynı harfler tek harfe iner.

Örnekler: `قلم` → `قلم`/`قلم`; `كتاب` ve `كتب` → `کتب`/`کتب`; `كلمه` ve `كلمة` → `کلمه`/`کلم`; `كوتاه` → `کوته`/`کت`; `قلّم` → `قلم`; `ملل` → `مل`.

## 4. Yargı kararlarının özeti

| Karar | Nerede | Sonuç |
| --- | --- | --- |
| Kef birleştirmesi | Arapça D/E | `ك`, `ک`, `گ`, `ڭ` loose modda tek harf; strict modda ayrı |
| Hamza silme | Arapça E | `مسئله` = `مسله` (loose); strict'te ayrı |
| He / te-marbuta | Arapça D | `مدرسه` = `مدرسة` |
| Ye birleştirmesi | Arapça D | `عربي` = `عربی` = `عربى` |
| ŋ → ng | Latin 3 | `ŋ` iki harfe açılır |
| w → v | Latin iskelet | full'de v, lean'de düşer |
| q → k | Latin iskelet | `qalem` = `kalem` |
| x → ks | Latin iskelet | `x` iki harfe açılır |
| lean'de v/y/h/ğ/ع düşmesi | Her iki iskelet | Yalın iskelet yalnızca "gövde" ünsüzlerini tutar |
