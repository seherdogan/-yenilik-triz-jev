# frozen_string_literal: true

require_relative "catalog"

module Yenilik
  # Altshuller çelişki matrisinin yazılım mühendisliği uyarlaması.
  # [iyileşen problem, kötüleşen parametre] => önerilen TRIZ çözüm anahtarları
  module ContradictionMatrix
    MATRIX = {
      [:latency, :resource_cost]       => %i[local_quality async_queue dynamic_config caching],
      [:latency, :complexity]          => %i[caching local_quality abstraction feedback_automation],
      [:latency, :dependency]          => %i[local_quality abstraction caching parallelization],
      [:latency, :consistency]         => %i[caching staged_validation async_queue feedback_automation],
      [:latency, :mastery]             => %i[local_quality feedback_automation abstraction caching],

      [:review_bottleneck, :resource_cost] => %i[staged_validation feedback_automation local_quality],
      [:review_bottleneck, :complexity]    => %i[staged_validation abstraction feedback_automation self_service],
      [:review_bottleneck, :dependency]    => %i[abstraction staged_validation copying],
      [:review_bottleneck, :consistency]   => %i[staged_validation feedback_automation copying],
      [:review_bottleneck, :mastery]       => %i[staged_validation feedback_automation self_service abstraction],

      [:reliability, :resource_cost]   => %i[local_quality feedback_automation dynamic_config],
      [:reliability, :complexity]      => %i[abstraction feedback_automation copying staged_validation],
      [:reliability, :dependency]      => %i[abstraction copying self_service],
      [:reliability, :consistency]     => %i[staged_validation copying feedback_automation],
      [:reliability, :mastery]         => %i[feedback_automation self_service abstraction],

      [:scalability, :resource_cost]   => %i[dynamic_config caching async_queue local_quality],
      [:scalability, :complexity]      => %i[async_queue abstraction parallelization],
      [:scalability, :dependency]      => %i[abstraction parallelization dynamic_config],
      [:scalability, :consistency]     => %i[async_queue parallelization staged_validation copying],
      [:scalability, :mastery]         => %i[dynamic_config feedback_automation abstraction],

      [:delivery_speed, :resource_cost] => %i[dynamic_config parallelization local_quality],
      [:delivery_speed, :complexity]    => %i[abstraction dynamic_config staged_validation],
      [:delivery_speed, :dependency]    => %i[abstraction copying self_service],
      [:delivery_speed, :consistency]   => %i[staged_validation copying dynamic_config feedback_automation],
      [:delivery_speed, :mastery]       => %i[feedback_automation self_service staged_validation]
    }.freeze

    # Problem veya çelişki "diğer" ise matristen doğrudan satır yoktur: genel TRIZ sepeti.
    FALLBACK = %i[caching parallelization staged_validation abstraction async_queue].freeze

    module_function

    def solution_keys(improve:, worsen:)
      MATRIX.fetch([improve, worsen]) { FALLBACK }
    end

    # Kullanıcıya ve modele sunulacak çözüm adayları (her zaman "diğer" ile biter).
    def candidates(improve:, worsen:)
      keys = solution_keys(improve:, worsen:)
      keys.map { |key| Catalog.fetch(Catalog::SOLUTIONS, key) } + [Catalog::OTHER]
    end

    def known_pair?(improve:, worsen:)
      MATRIX.key?([improve, worsen])
    end
  end
end
