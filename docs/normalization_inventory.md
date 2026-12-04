# Veri karakter envanteri (ÖLÇÜLDÜ, 2026-12-04, kaynak: data/staging/merged.jsonl, 8.374 girdi)

## RTL notları
- Veri mantıksal sırada (ilk harf bellekte ilk). Ters çevrilmiş dize bulunmadı. Ek soyma mantıksal sondan yapılır (ekranda soldan).
- LRM/RLM/LRE/RLE/PDF/isolate karakterleri: 0 adet.
- ZWNJ (U+200C): Arapça yazıda 36, tüm alanlarda 72 geçiş. Soft hyphen (U+00AD): 5.
- Latin karşılık alanında Arapça harfler (ي ن ل ب م ...) ve harekeler geçen satırlar var: Latin alanı temiz değil, ayrı temizlik gerekir.

## Arapça yazı alanı: 74 farklı karakter
- Yeh: ی U+06CC 1.732, ي U+064A 1.245, ى U+0649 17, ئ 154 (veride Farsça ye baskın).
- Kef: ک U+06A9 673, ك U+0643 268, گ 432, ڭ U+06AD 12.
- He: ه 2.129, ة 35.
- Elif: ا 6.489, آ 430, أ 66, إ 16.
- Osmanlıca harfler: پ 251, چ 205, ژ 30, گ 432, ڭ 12.
- Harekeler (U+064E–0652, 0654, 0670): toplam ~20 geçiş. Tatweel U+0640: 4.
- Sunum biçimleri (U+FB50–FEFF): yaklaşık 20 karakter (ör. U+FE8D, FEF4, FEFB lam-elif ligatürü). NFKC ile çözülmeli.
- Boşluk: 1.199 (çok sözcüklü girdiler, izafet/tamlama).
- Arapça alanında yanlışlıkla Latin harfler: i, c, m, û (5 geçiş). Bunlar kaynak hatası, bayraklanacak.
- U+06A2 (ڢ, "feh with dot moved below"): 2 geçiş, olağan dışı.

## Latin alanı
- Sık: â 4.341, î 1.386, û 700, ş, ü, ç, ı, ğ, ö.
- Apostrof ' 368 (ayn/hamza işareti olarak).
- Tarama sistemi dışı karakterler: ā ḥ ŋ ī ū ṣ ṭ ẓ ḳ ġ ˁ ʿ ʾ ˀ ṅ ż ẕ ñ é ê ô (IJMES benzeri). Bu satırlar TDK tarzı yazıma çevrilmeli veya bayraklanmalı.
- Boşluk veya noktalama içeren Latin karşılık: 1.296 (çok sözcüklü).
