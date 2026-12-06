# Yenilik Algoritması — Yazılım Mühendisliği için TRIZ × System 1 (Jev)

`ruby yenilik.rb` ile çalışan bir terminal oyunu. Sen (System 2, "düşünce hızı") ile
**TypeSafe Jev** (System 1 karar modeli, "ışık hızı") aynı sabit seçenek kümesinden **paralel**
seçim yaparsınız. Modelin cevabı karneye kadar gizlidir. Sonunda olasılık tabanlı bir karne,
ceza puanları, rozetler ve canlı **ms** cinsinden hız ölçümü basılır.

```
Adım 1  Niyet      → "AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu."
Adım 2  Problem    → 5 güçlü aday + Diğer/hiçbiri        (sen ↔ Jev, paralel)
Adım 3a Çelişki    → "Bunu çözerken ne bozulur?"           (sen ↔ Jev, paralel)
Adım 3b TRIZ çözüm → çelişki matrisinden adaylar + Diğer  (sen ↔ Jev, paralel)
Adım 4  Karne      → olasılık × puan, sıra × ceza, rozet, seviye, hız notu
```

## Kurulum ve çalıştırma

Gereksinim: Ruby 3.4 (`.ruby-version`). Gem kurulumu gerekmez, yalnızca standart kütüphane kullanılır.

```bash
git clone <bu-repo>
cd <bu-repo>
export OPENROUTER_API_KEY=sk-or-...        # https://openrouter.ai/keys  (koda ASLA yazılmaz)
ruby yenilik.rb
```

Windows PowerShell: `$env:OPENROUTER_API_KEY = "sk-or-..."; ruby yenilik.rb`

| Ortam değişkeni | Varsayılan | Açıklama |
|---|---|---|
| `OPENROUTER_API_KEY` | — (zorunlu) | `ENV.fetch` ile okunur; yoksa program fail-closed çıkar |
| `JEV_MODEL` | `typesafe/jev-1.14` | ör. `~typesafe/jev-latest`, `typesafe/jev-1.13` |
| `DECISIONS_URL` | `https://openrouter.ai/api/alpha/decisions` | Decisions API uç noktası |
| `NO_COLOR` | — | Renkleri kapatır |

Testler (ağ gerektirmez):

```bash
rake test
# 32 runs, 229 assertions, 0 failures, 0 errors, 0 skips
```

## Neden System 1 karar modeli?

Generative LLM (System 2) bir soruya saniyeler içinde sayfalarca metin üretir. Jev ise **metin üretmez**:
uygulama durumunu (`state`) ve tipli soruları (`choice`, `noul`, `score`) alır, önceden tanımlı her
etikete bir olasılık döndürür. Bu projede her adım bir `choice` sorusudur:

```json
POST https://openrouter.ai/api/alpha/decisions
{
  "model": "typesafe/jev-1.14",
  "state": "AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.",
  "questions": {
    "improve": {
      "type": "choice",
      "instructions": "Which software engineering problem should be improved first? ...",
      "criteria": { "latency": "Performans / yanıt süresi: ...", "review_bottleneck": "...", "other": "..." }
    },
    "worsen": { "type": "choice", "criteria": { "...": "..." } }
  }
}
```

Cevaptaki `answers.<id>.probabilities` karneye doğrudan girer. Problem ve çelişki soruları **tek istekte**,
çözüm sorusu (adaylar senin seçtiğin çelişki çiftine bağlı olduğu için) ikinci istekte sorulur. Her iki
istek de sen menüde seçim yaparken arka planda (`Thread`) çalışır.

## Oyunlaştırma kuralları

| Kural | Değer |
|---|---|
| Uyum puanı | Modelin **senin seçimine** verdiği olasılık × 100 |
| Refleks bonusu | Modelin 1. tercihini bulursan +10 |
| Ceza puanı | Modelin 2. tercihi → 2, 3. tercihi → 4, daha aşağısı → 6 (her ceza = −10 net puan) |
| Fail-closed | Model `refusal` verirse, en güçlü adayı **Diğer/hiçbiri** ise veya en yüksek olasılık < %40 ise ceza yok + uyarı |
| "Diğer" dersen | Model kendinden eminse 1 ceza + uyarı; model de belirsizse **Fail-Closed Bekçisi** rozeti |
| Tur rozeti | Net ≥300 Altshuller Ustası · ≥200 TRIZ Kalfası · ≥100 Çelişki Avcısı · altı Çaylak Mühendis |
| Ek rozetler | Refleks Rozeti (tüm adımlar isabet), Sıfır Ceza, Fail-Closed Bekçisi |
| Seviye | Her 150 XP'de bir seviye; birden fazla tur oynanabilir, oturum sonunda özet tablo |
| Model hatası | API hatasında **sahte/rastgele karne basılmaz**; tur puanlanmaz |

### TRIZ çelişki matrisi (yazılım uyarlaması)

5 problem × 5 çelişki = 25 hücre; her hücre 3–4 TRIZ ilkesi önerir (`lib/yenilik/contradiction_matrix.rb`).
Kullanılan ilkeler: #1 Bölme (paralelleştirme), #2 Ayırma (asenkron kuyruk), #3 Yerel Kalite (sıcak yol),
#10 Ön Eylem (önbellekleme), #11 Önceden Tedbir (kademeli doğrulama), #15 Dinamiklik (feature flag/autoscale),
#23 Geri Besleme (otomatik ölçüm/inceleme), #24 Aracı (soyutlama), #25 Kendi Kendine Hizmet, #26 Kopyalama
(gölge trafik/staging). Problem veya çelişki "Diğer" ise genel TRIZ sepeti gösterilir ve kullanıcı uyarılır.

## Örnek terminal karnesi

> Not: Aşağıdaki çıktı, ağsız test altyapısındaki `FakeClient` ile (sabit 182 ms gecikme) üretilmiştir;
> olasılıklar gerçek Jev yanıtı değildir. Format, gerçek API ile çalışırken basılan karnenin aynısıdır
> (girdi borudan verildiği için "Sen ms" sütunu 0 görünür).

```
════════════ KARNE — Tur 1 ════════════
Adım 2 (Problem): Model %85 Kod inceleme darboğazı dedi (2. güçlü: %10 Güvenilirlik / hata oranı). Sen Kod inceleme darboğazı dedin → isabet! +95 puan (refleks bonusu dahil).
Adım 3a (Çelişki): Model %60 Teknik hakimiyet azalır dedi (2. güçlü: %30 Doğruluk / veri tutarlılığı azalır). Sen Teknik hakimiyet azalır dedin → isabet! +70 puan (refleks bonusu dahil).
Adım 3b (Çözüm): Model %80 Kademeli doğrulama dedi (2. güçlü: %15 Otomatik geri besleme). Sen Otomatik geri besleme dedin → 2 ceza puanı (+15 uyum puanı).

+------------+-------------------------+-------------------------+----------+----------+--------+------+------+
| Adım       | Sen                     | Model(1.)               | Olasılık | Model ms | Sen ms | Puan | Ceza |
+------------+-------------------------+-------------------------+----------+----------+--------+------+------+
| 2 Problem  | Kod inceleme darboğazı  | Kod inceleme darboğazı  | %85      | 182      | 0      | +95  | 0    |
| 3a Çelişki | Teknik hakimiyet azalır | Teknik hakimiyet azalır | %60      | 182      | 0      | +70  | 0    |
| 3b Çözüm   | Otomatik geri besleme   | Kademeli doğrulama      | %15      | 182      | 0      | +15  | -2   |
+------------+-------------------------+-------------------------+----------+----------+--------+------+------+
Uyum puanı: 180  |  Ceza: 2 (×10)  |  Net: 160
Tur rozeti: Çelişki Avcısı
Toplam XP: 160  →  Seviye 2

⚡ HIZ ÖLÇÜM NOTU
  System 1 (Jev) istekleri: 182 ms (ortalama 182 ms, en hızlı 182 ms; ağ gidiş-dönüş dahil, istemci tarafı ölçüm).
  System 2 generative LLM referansı: 5–11 sn (sayfalarca metin üretimi) → Jev bu turda ~27–60 kat daha hızlı karar verdi.
  Düşünce hızın (seçim başına ortalama): 0 ms. Model refleksle karar verdi; sen doğru yerde sabrettin mi?

════════ OTURUM ÖZETİ ════════
+-----+------------------------------------------+-----+----------------+
| Tur | Niyet                                    | Net | Rozet          |
+-----+------------------------------------------+-----+----------------+
| 1   | AI ile günde 10.000 satır kod üretiyoruz | 160 | Çelişki Avcısı |
+-----+------------------------------------------+-----+----------------+
```

### Hız ölçüm notu (100 puan maddesi)

- Gecikme, `Process.clock_gettime(CLOCK_MONOTONIC)` ile **istemci tarafında** her istek için ölçülür
  (Decisions API yanıtında gecikme alanı yoktur); ağ gidiş-dönüşü dahildir. Karnede her satırda ve
  "HIZ ÖLÇÜM NOTU" bölümünde canlı gösterilir.
- Kıyas referansı: ders notundaki generative LLM süresi (5–11 sn). Karne, ölçülen ortalamaya göre kaç kat
  hızlı olduğunu hesaplar. TypeSafe'in kendi barındırdığı servis için duyurulan tipik karar gecikmesi
  ~70–500 ms'dir ([Microsoft Tech Community][ms]); Vercel, TypeSafe'in kendi iş akışı değerlendirmelerinde
  Jev'in LLM'lerden "193,6 kata kadar daha hızlı ve 444,6 kata kadar daha ucuz" olduğunu bildirdiğini
  aktarır ([Vercel changelog][vercel]). Bunlar üretici beyanıdır; bu projede ölçülen değer esastır.
- Kullanıcının her seçimdeki düşünme süresi de ms olarak tutulur: "düşünce hızı" ile "ışık hızı" yan yana.

---

## Araştırma: Fortune 500 + TypeSafe Jev kullanım senaryosu

**Kural:** yalnızca doğrulanabilir kaynaktaki bilgiler yazıldı; erişim tarihi 6 Aralık 2026.

### Örnek: Microsoft — Microsoft Foundry ajanlarında Jev'i "karar katmanı" olarak kullanmak

- **Şirket:** Microsoft (Fortune 500).
- **Kaynak:** Microsoft Tech Community, *Azure Developer Community Blog* — "Using Jev with Agents in Microsoft
  Foundry for Model Evaluation" (Microsoft rozetli yazar *Robin_Lester*, Eylül 2026).
  <https://techcommunity.microsoft.com/blog/azuredevcommunityblog/using-jev-with-agents-in-microsoft-foundry-for-model-evaluation/4559851>
- **Çözülen problem:** Foundry'deki bir model/ajan akışında, serbest metin üretmek yerine **tipli bir karar**
  (Choice / Score / Yes-No olasılığı) gereken adımlar — örnekte müşteri destek talebi önceliklendirme (triage)
  ve model değerlendirme. Önerilen mimari:
  `Kullanıcı/Uygulama → Foundry modeli veya ajanı → Jev kararı → deterministik iş mantığı → aksiyon/yanıt`.
  Foundry ajanı Jev'i bir OpenAPI aracı (tool) olarak Bearer anahtarla çağırır.
- **Neden LLM yerine Jev?** (yazıdaki gerekçeler)
  - Jev, genel amaçlı metin üretimi yerine bu tür bir iş yükü için tasarlanmıştır; "string üretiminden
    vazgeçip tip-güvenli yapılandırılmış değerler" döndürür → çıktı doğrudan deterministik koda bağlanabilir,
    serbest metin ayrıştırma riski yoktur.
  - Çıktılar token token sırayla değil paralel üretilir; barındırılan servis için tipik karar gecikmesi
    **~70–500 ms** olarak duyurulmuştur.
  - Maliyet: Jev 1.13 için milyon girdi token'ı başına **$0,042**, çıktı token'ları ücretsiz.
  - Kararlar bir **güven/olasılık** değeri taşır; bu değer eşik koyma ve belirsiz durumları insan
    incelemesine yönlendirme için kullanılabilir (bu projedeki fail-closed davranışının da gerekçesi).
- **Sınır / dürüstlük notu:** Bu, Microsoft'un resmi topluluk blogunda yayımlanmış bir **entegrasyon deseni
  ve örnek uygulamadır**; Microsoft'un Jev'i belirli bir ürününde canlı (production) kullandığına dair resmi
  bir müşteri vakası değildir. Yazı ayrıca Jev'in SHAP gibi açıklanabilirlik araçlarının yerini tutmadığını belirtir.

### Fortune 500 genelindeki benimseme beyanları (isimsiz)

| Kaynak | Beyan | Not |
|---|---|---|
| TypeSafe blog, "TypeSafe A raises Series AI" (9 Ekim 2026) — <https://typesafe.ai/blog/series-ai> | "A third of the Fortune 500 are getting their Jev on." | Üretici beyanı, şirket adı verilmiyor |
| a16z, "Investing in TypeSafe AI" (9 Ekim 2026) — <https://a16z.com/announcement/investing-in-typesafe-ai/> | "25% of the fortune 500 enterprises have integrated Jev." | Yatırımcı beyanı; TypeSafe'in "üçte bir" rakamıyla çelişiyor |

İki rakam birbiriyle tutarsızdır ve bağımsız olarak doğrulanmamıştır; araştırmada **isimle anılan, kaynaklı bir
Fortune 500 canlı müşteri vakası bulunamamıştır**. Bu nedenle somut örnek olarak yukarıdaki Microsoft kaynağı,
genel tablo için ise bu iki beyan verilmiş; tahmin veya uydurma eklenmemiştir.

### Bu projeye yansıması

Microsoft örneğindeki desen bu oyunda birebir uygulanır: Jev serbest metin üretmez, sabit bir seçenek kümesine
olasılık verir; deterministik Ruby kodu (puanlama, ceza, rozet) bu olasılıkları kullanır; olasılık düşük veya en
güçlü aday "Diğer/hiçbiri" ise karar **fail-closed** olarak insana (kullanıcıya) uyarıyla bırakılır.

### Kaynakça

1. Microsoft Tech Community — Using Jev with Agents in Microsoft Foundry for Model Evaluation:
   <https://techcommunity.microsoft.com/blog/azuredevcommunityblog/using-jev-with-agents-in-microsoft-foundry-for-model-evaluation/4559851>
2. TypeSafe AI Blog — TypeSafe A raises Series AI: <https://typesafe.ai/blog/series-ai>
3. a16z — Investing in TypeSafe AI: <https://a16z.com/announcement/investing-in-typesafe-ai/>
4. Vercel Changelog — TypeSafe AI Jev now available on AI Gateway (16 Eylül 2026):
   <https://vercel.com/changelog/typesafe-ai-jev-now-available-on-ai-gateway>
5. OpenRouter — Jev rehberi ve Decisions API: <https://openrouter.ai/docs/guides/community/jev>,
   <https://openrouter.ai/docs/guides/community/jev-tutorial>

[ms]: https://techcommunity.microsoft.com/blog/azuredevcommunityblog/using-jev-with-agents-in-microsoft-foundry-for-model-evaluation/4559851
[vercel]: https://vercel.com/changelog/typesafe-ai-jev-now-available-on-ai-gateway

## Proje yapısı

```
yenilik.rb                       giriş noktası (ENV.fetch → CLI)
lib/yenilik.rb                   yükleyici
lib/yenilik/catalog.rb           sabit seçenek kümeleri + senaryolar
lib/yenilik/contradiction_matrix.rb  TRIZ çelişki matrisi
lib/yenilik/decision_client.rb   Net::HTTP + JSON Decisions API istemcisi
lib/yenilik/decision.rb          kalibreli olasılık değer nesnesi
lib/yenilik/scorer.rb            puan / ceza / rozet / seviye / fail-closed
lib/yenilik/report_card.rb       karne + hız ölçüm notu
lib/yenilik/ui.rb, cli.rb        terminal G/Ç ve 4 adımlı akış
test/                            Minitest (ağsız, sahte transport/istemci)
AGENTS.md (CLAUDE.md → AGENTS.md)  proje kuralları
```
