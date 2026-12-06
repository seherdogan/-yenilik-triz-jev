# frozen_string_literal: true

require_relative "test_helper"

class ScorerTest < Minitest::Test
  include TestSupport

  SOL = Yenilik::Catalog::SOLUTIONS

  def score(user_key, dist, options = SOL)
    Yenilik::Scorer.score_step(step: "3b", title: "Çözüm", user_choice: opt(options, user_key),
                               decision: decision_for(options, dist))
  end

  def test_match_gets_agreement_plus_bonus_and_no_penalty
    result = score(:caching, caching: 0.80, parallelization: 0.15, other: 0.05)
    assert_equal :match, result.status
    assert_equal 90, result.points
    assert_equal 0, result.penalty
  end

  def test_second_choice_gets_two_penalty_points
    result = score(:parallelization, caching: 0.80, parallelization: 0.15, other: 0.05)
    assert_equal :miss, result.status
    assert_equal 2, result.penalty
    assert_equal 15, result.points
  end

  def test_third_and_lower_ranks_get_bigger_penalties
    dist = { caching: 0.70, parallelization: 0.15, abstraction: 0.10, async_queue: 0.05 }
    assert_equal 4, score(:abstraction, dist).penalty
    assert_equal 6, score(:async_queue, dist).penalty
    assert_equal 6, score(:copying, dist).penalty, "modelin olasılık vermediği seçenek en alta düşer"
  end

  def test_fail_closed_when_model_top_is_other
    result = score(:caching, other: 0.70, caching: 0.20, parallelization: 0.10)
    assert_equal :uncertain, result.status
    assert_equal 0, result.penalty
    assert Yenilik::Scorer.fail_closed?(result.decision)
  end

  def test_fail_closed_when_model_is_below_threshold
    result = score(:abstraction, caching: 0.35, parallelization: 0.33, abstraction: 0.32)
    assert_equal :uncertain, result.status
    assert_equal 0, result.penalty
  end

  def test_user_other_against_confident_model_gets_small_penalty
    result = score(:other, caching: 0.90, other: 0.10)
    assert_equal :user_other, result.status
    assert_equal Yenilik::Scorer::USER_OTHER_PENALTY, result.penalty
  end

  def test_refusal_is_not_scored
    decision = Yenilik::Decision.new(question_id: "q", refused: true)
    result = Yenilik::Scorer.score_step(step: "2", title: "Problem", user_choice: opt(SOL, :caching), decision:)
    assert_equal :refused, result.status
    assert_equal [0, 0], [result.points, result.penalty]
  end

  def test_net_score_badges_and_levels
    results = [
      score(:caching, caching: 0.9, other: 0.1),
      score(:caching, caching: 0.8, parallelization: 0.2),
      score(:parallelization, caching: 0.8, parallelization: 0.2)
    ]
    assert_equal 100 + 90 + 20, Yenilik::Scorer.total_points(results)
    assert_equal 2, Yenilik::Scorer.total_penalty(results)
    assert_equal 190, Yenilik::Scorer.net_score(results)
    assert_equal "Çelişki Avcısı", Yenilik::Scorer.round_badge(results)
    assert_equal 1, Yenilik::Scorer.level_for(0)
    assert_equal 2, Yenilik::Scorer.level_for(150)
  end

  def test_special_badges
    perfect = [score(:caching, caching: 0.9, other: 0.1), score(:abstraction, abstraction: 0.7, caching: 0.3)]
    badges = Yenilik::Scorer.special_badges(perfect)
    assert(badges.any? { |b| b.start_with?("Refleks") })
    assert_includes badges, "Sıfır Ceza"

    guard = [score(:other, other: 0.6, caching: 0.4)]
    assert(Yenilik::Scorer.special_badges(guard).any? { |b| b.start_with?("Fail-Closed") })
  end
end
