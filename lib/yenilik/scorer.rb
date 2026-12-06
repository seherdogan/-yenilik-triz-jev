# frozen_string_literal: true

require_relative "catalog"
require_relative "decision"

module Yenilik
  # Bir adımın karne satırı.
  StepResult = Data.define(:step, :title, :user_choice, :decision, :points, :penalty, :status, :user_ms) do
    def match? = status == :match
    def warning? = %i[uncertain refused user_other].include?(status)
  end

  # Olasılık tabanlı oyunlaştırma kuralları.
  #
  #  - Uyum puanı  = modelin SENİN seçimine verdiği olasılık × 100 (kalibre uyum).
  #  - Modelin 1. tercihini bulursan +10 refleks bonusu.
  #  - Ceza puanı  = sıraya göre: 2. tercih → 2, 3. tercih → 4, daha aşağısı → 6.
  #    Her ceza puanı net puandan 10 düşer.
  #  - FAIL-CLOSED: model reddederse, en güçlü adayı "diğer/hiçbiri" ise ya da
  #    en yüksek olasılık eşiğin altındaysa ceza uygulanmaz, uyarı verilir.
  module Scorer
    CONFIDENCE_THRESHOLD = 0.40
    MATCH_BONUS = 10
    PENALTY_BY_RANK = { 1 => 0, 2 => 2, 3 => 4 }.freeze
    MAX_RANK_PENALTY = 6
    USER_OTHER_PENALTY = 1
    POINTS_PER_PENALTY = 10

    ROUND_BADGES = [
      [300, "Altshuller Ustası"],
      [200, "TRIZ Kalfası"],
      [100, "Çelişki Avcısı"],
      [-Float::INFINITY, "Çaylak Mühendis"]
    ].freeze

    LEVEL_XP = 150

    module_function

    def fail_closed?(decision)
      return true if decision.nil? || decision.refused?
      return true if decision.top.nil?

      decision.top.other? || decision.top_probability < CONFIDENCE_THRESHOLD
    end

    def score_step(step:, title:, user_choice:, decision:, user_ms: nil)
      points, penalty, status = evaluate(user_choice, decision)
      StepResult.new(step:, title:, user_choice:, decision:, points:, penalty:, status:, user_ms:)
    end

    def evaluate(user_choice, decision)
      return [0, 0, :refused] if decision.nil? || decision.refused?

      agreement = (decision.probability_for(user_choice) * 100).round
      rank = decision.rank_of(user_choice)

      if rank == 1
        [agreement + MATCH_BONUS, 0, fail_closed?(decision) ? :uncertain : :match]
      elsif fail_closed?(decision)
        [agreement, 0, :uncertain]
      elsif user_choice.other?
        [agreement, USER_OTHER_PENALTY, :user_other]
      else
        [agreement, PENALTY_BY_RANK.fetch(rank, MAX_RANK_PENALTY), :miss]
      end
    end

    def total_points(results) = results.sum(&:points)
    def total_penalty(results) = results.sum(&:penalty)

    def net_score(results)
      total_points(results) - (total_penalty(results) * POINTS_PER_PENALTY)
    end

    def round_badge(results)
      score = net_score(results)
      ROUND_BADGES.find { |threshold, _| score >= threshold }.last
    end

    # Ek rozetler: Enumerable ile kural kümesi.
    def special_badges(results)
      badges = []
      badges << "Refleks Rozeti (tüm adımlarda modelin 1. tercihi)" if results.any? && results.all?(&:match?)
      badges << "Fail-Closed Bekçisi (belirsizlikte 'diğer' dedin)" if results.any? { |r| fail_closed_guard?(r) }
      badges << "Sıfır Ceza" if results.any? && total_penalty(results).zero?
      badges
    end

    def fail_closed_guard?(result)
      result.user_choice.other? && fail_closed?(result.decision)
    end

    def level_for(xp)
      (xp.clamp(0, Float::INFINITY) / LEVEL_XP).floor + 1
    end
  end
end
