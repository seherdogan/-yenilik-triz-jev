# frozen_string_literal: true

module Yenilik
  # Bir seçenek: anahtar Symbol (kod içi), API'ye String olarak gider.
  Option = Data.define(:key, :label, :description, :triz) do
    def initialize(key:, label:, description:, triz: nil)
      super
    end

    def api_key = key.to_s
    def other? = key == Catalog::OTHER_KEY
  end

  # Sabit seçenek kümeleri. Karar modeli de kullanıcı da yalnızca bu kümeden seçer.
  module Catalog
    OTHER_KEY = :other

    OTHER = Option.new(
      key: OTHER_KEY,
      label: "Diğer / hiçbiri",
      description: "Listedeki seçeneklerin hiçbiri bu duruma uymuyor."
    )

    # Adım 2 — iyileştirilecek problem (TRIZ: iyileşen parametre)
    PROBLEMS = [
      Option.new(key: :latency, label: "Performans / yanıt süresi",
                 description: "Uygulama, sayfa veya API yavaş; kullanıcı bekliyor, gecikme yüksek."),
      Option.new(key: :review_bottleneck, label: "Kod inceleme darboğazı",
                 description: "AI ile çok fazla kod üretiliyor; code review, PR kuyruğu ve kalite kontrol yetişmiyor."),
      Option.new(key: :reliability, label: "Güvenilirlik / hata oranı",
                 description: "Prod ortamında çökme, hata, kesinti; testler yetersiz, regresyon çok."),
      Option.new(key: :scalability, label: "Ölçeklenebilirlik",
                 description: "Kullanıcı veya veri yükü artınca sistem dayanamıyor, kaynaklar yetmiyor."),
      Option.new(key: :delivery_speed, label: "Geliştirme / teslim hızı",
                 description: "Özellik geliştirme ve dağıtım (deploy) çok uzun sürüyor, ekip yavaş ilerliyor."),
      OTHER
    ].freeze

    # Adım 3a — çözerken bozulan şey (TRIZ: kötüleşen parametre / çelişki)
    CONTRADICTIONS = [
      Option.new(key: :resource_cost, label: "Bellek / altyapı maliyeti artar",
                 description: "Daha fazla RAM, CPU, sunucu veya bulut faturası gerekir."),
      Option.new(key: :complexity, label: "Karmaşıklık / bakım yükü artar",
                 description: "Kod ve mimari karmaşıklaşır, bakım ve hata ayıklama zorlaşır."),
      Option.new(key: :dependency, label: "Dış bağımlılık artar",
                 description: "Yeni kütüphane, servis veya sağlayıcıya bağımlı hale gelinir."),
      Option.new(key: :consistency, label: "Doğruluk / veri tutarlılığı azalır",
                 description: "Bayat veri, yarış durumu, tutarsız sonuç veya kalite düşüşü riski artar."),
      Option.new(key: :mastery, label: "Teknik hakimiyet azalır",
                 description: "Ekip kodu ve sistemi daha az anlar; bilgi birikimi ve sahiplik zayıflar."),
      OTHER
    ].freeze

    # Adım 3b — TRIZ ilkelerinin yazılım mühendisliği karşılıkları
    SOLUTIONS = [
      Option.new(key: :caching, label: "Önbellekleme", triz: "#10 Ön Eylem",
                 description: "Sonucu önceden hesaplayıp sakla; tekrar eden işi bir kez yap."),
      Option.new(key: :parallelization, label: "Paralelleştirme / bölümleme", triz: "#1 Bölme",
                 description: "İşi parçalara böl, eşzamanlı veya dağıtık çalıştır (shard, worker)."),
      Option.new(key: :staged_validation, label: "Kademeli doğrulama", triz: "#11 Önceden Tedbir",
                 description: "Ucuz ve hızlı kontrolleri önce, pahalı derin kontrolleri sonra yap (lint → test → insan)."),
      Option.new(key: :abstraction, label: "Soyutlama / ara katman", triz: "#24 Aracı",
                 description: "Arayüz, adaptör veya ara katman ile bağımlılığı ve karmaşıklığı izole et."),
      Option.new(key: :async_queue, label: "Asenkron kuyruk", triz: "#2 Ayırma",
                 description: "Ağır işi ana akıştan ayırıp kuyruğa ve arka plan işçisine taşı."),
      Option.new(key: :feedback_automation, label: "Otomatik geri besleme", triz: "#23 Geri Besleme",
                 description: "Metrik, test, otomatik inceleme ve alarmlarla sürekli ölç ve düzelt."),
      Option.new(key: :dynamic_config, label: "Dinamiklik (feature flag, autoscale)", triz: "#15 Dinamiklik",
                 description: "Sistemi çalışma anında ayarlanabilir yap: feature flag, otomatik ölçekleme."),
      Option.new(key: :copying, label: "Kopya / gölge ortam", triz: "#26 Kopyalama",
                 description: "Gerçek sistem yerine kopyası üzerinde dene: shadow traffic, staging, replika."),
      Option.new(key: :local_quality, label: "Yerel optimizasyon (sıcak yol)", triz: "#3 Yerel Kalite",
                 description: "Her yeri değil, sadece darboğaz olan sıcak yolu profilleyip optimize et."),
      Option.new(key: :self_service, label: "Kendi kendine hizmet", triz: "#25 Kendi Kendine Hizmet",
                 description: "Sistem kendini onarsın / belgelesin: self-healing, otomatik kod üretimiyle test üretimi."),
      OTHER
    ].freeze

    # Birden fazla tur/senaryo için hazır niyetler
    SCENARIOS = [
      "Uygulamam çok yavaş, API yanıtları 3 saniyeyi geçiyor.",
      "AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.",
      "Oyunumuz kalabalık sunucularda çöküyor, oyuncu sayısı artınca lag başlıyor.",
      "Her deploy sonrası prod'da yeni hatalar çıkıyor, geri almak zorunda kalıyoruz.",
      "Frontend ekibi yeni özellikleri haftalarca teslim edemiyor."
    ].freeze

    module_function

    def find(options, key)
      options.find { |option| option.key == key }
    end

    def fetch(options, key)
      find(options, key) || raise(KeyError, "Bilinmeyen seçenek: #{key.inspect}")
    end

    # API'den gelen String anahtarı güvenle Option'a çevirir.
    # Bilinmeyen String'ler Symbol'e çevrilmez (to_sym ile sembol şişirme yok).
    def from_api(options, api_key)
      options.find { |option| option.api_key == api_key }
    end
  end
end
