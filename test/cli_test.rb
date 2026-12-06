# frozen_string_literal: true

require_relative "test_helper"

class CLITest < Minitest::Test
  include TestSupport

  DISTRIBUTIONS = {
    "improve" => { review_bottleneck: 0.85, reliability: 0.10, other: 0.05 },
    "worsen" => { mastery: 0.60, consistency: 0.30, other: 0.10 },
    "solution" => { staged_validation: 0.80, feedback_automation: 0.15, other: 0.05 }
  }.freeze

  def run_cli(input, client: FakeClient.new(DISTRIBUTIONS))
    out = StringIO.new
    ui = Yenilik::UI.new(input: StringIO.new(input), output: out, color: false)
    Yenilik::CLI.new(client:, ui:).run
    [out.string, client]
  end

  # Senaryo 2 → Problem 2 (code review) → Çelişki 5 (hakimiyet) → Çözüm 2 (feedback_automation) → çık
  def test_full_round_prints_report_card
    out, client = run_cli("2\n2\n5\n2\nh\n")

    assert_match(/ADIM 1/, out)
    assert_match(/ADIM 3b — Çelişki matrisi/, out)
    assert_match(/Adım 2 \(Problem\): Model %85 Kod inceleme darboğazı dedi/, out)
    assert_match(/Adım 3b \(Çözüm\): Model %80 Kademeli doğrulama dedi .* → 2 ceza puanı/, out)
    assert_match(/OTURUM ÖZETİ/, out)
    assert_equal 2, client.calls.size
    assert_match(/Getting worse \(contradiction\): Teknik hakimiyet/, client.calls.last.fetch(:state))
  end

  def test_multiple_rounds_and_custom_intent_with_invalid_input
    out, client = run_cli("6\nOyun sunucum yavaş\n9\n1\n1\n1\ne\n1\n1\n1\n1\nh\n")

    assert_match(/Lütfen 1 ile 6 arasında/, out)
    assert_match(/TUR 2/, out)
    assert_equal "Oyun sunucum yavaş", client.calls.first.fetch(:state)
    assert_equal 4, client.calls.size
  end

  def test_user_other_triggers_fail_closed_warning
    out, = run_cli("1\n6\n6\n1\nh\n")
    assert_match(/Fail-closed: seçeneklerde doğru cevap yok dedin/, out)
    assert_match(/genel TRIZ sepeti gösteriliyor/, out)
  end

  def test_api_error_does_not_fabricate_a_report
    failing = Object.new
    def failing.model = "broken"
    def failing.decide(**) = raise(Yenilik::DecisionClient::Error, "HTTP 401")

    out, = run_cli("1\n1\n1\n1\nh\n", client: failing)
    assert_match(/HTTP 401/, out)
    assert_match(/Bu tur puanlanmadı/, out)
    refute_match(/KARNE/, out)
  end

  def test_eof_exits_cleanly
    out, = run_cli("1\n")
    assert_match(/Çıkılıyor/, out)
  end
end
