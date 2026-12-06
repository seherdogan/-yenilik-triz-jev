# AGENTS.md — yenilik.rb proje kuralları

Bu dosya insan ve AI ajanlar (Claude Code, Codex, Cursor…) için tek kural kaynağıdır.
`CLAUDE.md` bu dosyaya sembolik bağdır; yalnızca burayı düzenleyin.

## Proje
Yazılım mühendisliği için TRIZ "Yenilik Algoritması" oyunu. Kullanıcı ile System 1 karar modeli
(TypeSafe Jev, OpenRouter Decisions API) aynı sabit seçenek kümesinden paralel seçim yapar;
sonunda olasılık tabanlı bir karne basılır.

Akış: Niyet → Problem → Çelişki → TRIZ Çözüm → Karne (birden fazla tur).

## Komutlar
| İş | Komut |
|---|---|
| Çalıştır | `OPENROUTER_API_KEY=sk-or-... ruby yenilik.rb` |
| Testler | `rake test` (veya `ruby -Itest -e 'Dir["test/*_test.rb"].each { require_relative _1 }'`) |
| Renk kapat | `NO_COLOR=1 ruby yenilik.rb` |
| Model değiştir | `JEV_MODEL=~typesafe/jev-latest ruby yenilik.rb` |
| Uç nokta değiştir | `DECISIONS_URL=https://... ruby yenilik.rb` |

Ruby sürümü: `.ruby-version` → 3.4. Yalnızca standart kütüphane (net/http, uri, json, openssl, minitest, rake).

## Dizin yapısı
- `yenilik.rb` — giriş noktası (yalnızca ENV okur ve CLI'ı başlatır)
- `lib/yenilik/catalog.rb` — sabit problem / çelişki / çözüm kümeleri (+ `other`)
- `lib/yenilik/contradiction_matrix.rb` — [problem, çelişki] → TRIZ çözüm adayları
- `lib/yenilik/decision_client.rb` — Net::HTTP + JSON Decisions API istemcisi, gecikme ölçümü
- `lib/yenilik/decision.rb` — kalibreli olasılık değer nesnesi
- `lib/yenilik/scorer.rb` — puan, ceza, rozet, seviye, fail-closed kuralları
- `lib/yenilik/report_card.rb` — karne satırları, tablo, hız ölçüm notu
- `lib/yenilik/ui.rb`, `lib/yenilik/cli.rb` — terminal G/Ç ve 4 adımlı akış
- `test/` — Minitest; ağ YOK, sahte transport / sahte istemci kullanılır

## Kurallar (zorunlu)
1. **Sır yok:** API anahtarı asla koda, teste, README'ye veya git geçmişine yazılmaz. Yalnızca
   `ENV.fetch("OPENROUTER_API_KEY")`. `.env` dosyaları `.gitignore` içindedir.
2. **Fail-closed:** Karar modeli yanıt vermezse, reddederse (`refusal`), en güçlü adayı `other` ise
   veya en yüksek olasılık `Scorer::CONFIDENCE_THRESHOLD` altındaysa ceza verilmez, uyarı basılır.
   Model hatasında sahte/rastgele karne üretilmez. `rand` ile karar üretmek yasaktır.
3. **Sessiz nil tuzaklarına karşı:** Hash erişiminde `fetch` / `dig`, opsiyonel zincirde `&.`.
4. **Symbol vs String:** Kod içi seçenek anahtarları Symbol; API'ye String gider. API'den gelen
   String'ler `Catalog.from_api` ile bilinen seçeneklere eşlenir — `to_sym` ile sembol üretilmez.
5. **Enumerable/bloklar:** `sort_by`, `max_by`, `filter_map`, `select`, `sum` tercih edilir.
6. **Yasak:** monkey patch (çekirdek sınıfları yeniden açmak) ve `method_missing`.
7. Değer nesneleri için `Data.define`; değiştirilebilir global durum yok.
8. Her davranış değişikliği bir test ile gelir; `rake test` yeşil olmadan commit edilmez.
9. Ağ gerektiren test yazılmaz: `DecisionClient` için `transport:` ve `clock:` enjekte edilir.

## Decisions API sözleşmesi (OpenRouter, alpha)
- `POST https://openrouter.ai/api/alpha/decisions`, `Authorization: Bearer $OPENROUTER_API_KEY`
- Gövde: `{ model, state, questions: { id => { type: "choice", instructions, criteria: { etiket => açıklama } } } }`
- Cevap: `answers[id].probabilities` (etiket → olasılık), `answers[id].choice`, `confidence`;
  reddetme: `{ "type": "refusal" }`. Gecikme alanı yoktur → istemci tarafında ölçülür.
