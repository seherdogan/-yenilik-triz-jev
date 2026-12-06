# frozen_string_literal: true

require_relative "test_helper"

class ReportCardTest < Minitest::Test
  include TestSupport

  SOL = Yenilik::Catalog::SOLUTIONS

  def result(user_key, dist)
    Yenilik::Scorer.score_step(step: "3b", title: "Çözüm", user_choice: opt(SOL, user_key),
                               decision: decision_for(SOL, dist, latency_ms: 180.0), user_ms: 4200)
  end

  def test_line_matches_assignment_format
    line = Yenilik::ReportCard.line_for(result(:parallelization, caching: 0.80, parallelization: 0.15, other: 0.05))
    assert_equal "Adım 3b (Çözüm): Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme / bölümleme). " \
                 "Sen Paralelleştirme / bölümleme dedin → 2 ceza puanı (+15 uyum puanı).", line
  end

  def test_fail_closed_line_warns_about_other
    line = Yenilik::ReportCard.line_for(result(:caching, other: 0.7, caching: 0.3))
    assert_match(/ceza yok \(fail-closed\)/, line)
    assert_match(/doğru cevap olmayabilir/, line)
  end

  def test_render_prints_table_totals_and_speed_note
    out = StringIO.new
    ui = Yenilik::UI.new(input: StringIO.new, output: out, color: false)
    Yenilik::ReportCard.new(ui).render([result(:caching, caching: 0.9, other: 0.1)], round: 1, total_xp: 100)

    text = out.string
    assert_match(/KARNE — Tur 1/, text)
    assert_match(/\| 3b Çözüm/, text)
    assert_match(/Net: 100/, text)
    assert_match(/HIZ ÖLÇÜM NOTU/, text)
    assert_match(/180 ms/, text)
    assert_match(/~28–61 kat daha hızlı/, text)
    assert_match(/Düşünce hızın .*4200 ms/, text)
  end
end
