# frozen_string_literal: true

require_relative "catalog"

module Yenilik
  # Karar modelinin tek bir soruya verdiği kalibreli cevap.
  # probabilities: { Option => Float } (yalnızca bilinen seçenekler)
  Decision = Data.define(:question_id, :probabilities, :confidence, :latency_ms, :refused) do
    def initialize(question_id:, probabilities: {}, confidence: nil, latency_ms: 0.0, refused: false)
      super
    end

    # Olasılığa göre azalan sıralı [Option, Float] listesi
    def ranked
      probabilities.sort_by { |option, prob| [-prob, option.key.to_s] }
    end

    def top = ranked.first&.first
    def top_probability = ranked.first&.last || 0.0
    def runner_up = ranked[1]&.first
    def runner_up_probability = ranked[1]&.last || 0.0

    def probability_for(option)
      probabilities.fetch(option, 0.0)
    end

    # 1 tabanlı sıra; modelin hiç olasılık vermediği seçenek en sona düşer.
    def rank_of(option)
      index = ranked.index { |candidate, _| candidate == option }
      index ? index + 1 : probabilities.size + 1
    end

    def refused? = refused
  end
end
