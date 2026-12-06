# frozen_string_literal: true

require_relative "catalog"
require_relative "contradiction_matrix"
require_relative "decision_client"
require_relative "scorer"
require_relative "report_card"
require_relative "ui"

module Yenilik
  # 4 adımlı akış: Niyet → Problem → Çelişki + TRIZ Çözüm → Karne. Birden çok tur.
  class CLI
    RoundSummary = Data.define(:round, :intent, :net, :badge)

    IMPROVE_Q = "improve"
    WORSEN_Q = "worsen"
    SOLUTION_Q = "solution"

    def initialize(client:, ui: UI.new)
      @client = client
      @ui = ui
      @report_card = ReportCard.new(ui)
      @xp = 0
      @summaries = []
    end

    def run
      banner
      round = 1
      loop do
        play_round(round)
        round += 1
        break unless @ui.yes?("\nYeni bir tur / senaryo oynamak ister misin? (e/h): ")
      end
      session_summary
    rescue EOFError, Interrupt
      @ui.say("\nÇıkılıyor...")
      session_summary
    end

    def play_round(round)
      @ui.say(@ui.paint("\n──────── TUR #{round} ────────", :magenta, :bold))

      # Adım 1 — Niyet / Problem girişi
      intent = ask_intent

      # Model, kullanıcı seçerken ARKA PLANDA (paralel) karar verir; cevabı karneye kadar gizli.
      first_call = async_decide(intent, [improve_question, worsen_question])

      # Adım 2 — İyileştirilecek problem
      @ui.say(@ui.paint("\nADIM 2 — Hangi problemi iyileştirmek istiyorsun?", :cyan, :bold))
      improve, improve_ms = pick(Catalog::PROBLEMS)
      warn_other(improve)

      # Adım 3a — Çelişki
      @ui.say(@ui.paint("\nADIM 3 — Bu problemi çözerken ne bozulur / negatif etkilenir? (çelişki)", :cyan, :bold))
      worsen, worsen_ms = pick(Catalog::CONTRADICTIONS)
      warn_other(worsen)

      # Adım 3b — TRIZ çözüm adayları (çelişki matrisinden)
      candidates = ContradictionMatrix.candidates(improve: improve.key, worsen: worsen.key)
      @ui.say(@ui.paint("\nADIM 3b — Çelişki matrisi: \"#{improve.label}\" iyileşirken \"#{worsen.label}\" bozuluyor.", :cyan, :bold))
      unless ContradictionMatrix.known_pair?(improve: improve.key, worsen: worsen.key)
        @ui.say(@ui.paint("  Matriste bu çift için satır yok; genel TRIZ sepeti gösteriliyor.", :yellow))
      end
      second_call = async_decide(solution_state(intent, improve, worsen), [solution_question(candidates)])
      solution, solution_ms = pick(candidates)

      @ui.say(@ui.paint("\nKarar modelinin cevapları toplanıyor...", :gray))
      decisions = first_call.value.merge(second_call.value)

      results = [
        Scorer.score_step(step: "2", title: "Problem", user_choice: improve, decision: decisions[IMPROVE_Q], user_ms: improve_ms),
        Scorer.score_step(step: "3a", title: "Çelişki", user_choice: worsen, decision: decisions[WORSEN_Q], user_ms: worsen_ms),
        Scorer.score_step(step: "3b", title: "Çözüm", user_choice: solution, decision: decisions[SOLUTION_Q], user_ms: solution_ms)
      ]

      @xp += [Scorer.net_score(results), 0].max
      @report_card.render(results, round:, total_xp: @xp)
      @summaries << RoundSummary.new(round:, intent:, net: Scorer.net_score(results), badge: Scorer.round_badge(results))
      results
    rescue DecisionClient::Error => e
      @ui.say(@ui.paint("\n✖ #{e.message}", :red))
      @ui.say(@ui.paint("Fail-closed: karar modeli yanıt vermeden rastgele/sahte karne basılmaz. Bu tur puanlanmadı.", :yellow))
      nil
    end

    private

    def banner
      border = "═" * 60
      @ui.say(@ui.paint("╔#{border}╗", :blue))
      @ui.say(@ui.paint("║  YENİLİK ALGORİTMASI — Yazılım Mühendisliği için TRIZ      ║", :blue, :bold))
      @ui.say(@ui.paint("║  Sen (System 2, düşünce hızı) vs. Jev (System 1, refleks)  ║", :blue))
      @ui.say(@ui.paint("╚#{border}╝", :blue))
      @ui.say("Karar modeli: #{@client.respond_to?(:model) ? @client.model : 'bilinmiyor'}  " \
              "(modelin cevabı karneye kadar gizli kalır)")
    end

    def ask_intent
      @ui.say(@ui.paint("\nADIM 1 — Niyetin / yaşadığın yazılım mühendisliği problemi nedir?", :cyan, :bold))
      Catalog::SCENARIOS.each_with_index { |text, i| @ui.say("  #{i + 1}) #{text}") }
      own = Catalog::SCENARIOS.size + 1
      @ui.say("  #{own}) Kendi niyetimi yazacağım")
      choice, _ms = @ui.choose("Seçimin (1-#{own}): ", (1..own).to_a)
      return Catalog::SCENARIOS.fetch(choice - 1) if choice < own

      loop do
        text = @ui.ask("Niyetini yaz: ")
        return text unless text.empty?

        @ui.say(@ui.paint("  Boş niyetle karar verilemez.", :yellow))
      end
    end

    def pick(options)
      options.each_with_index do |option, i|
        triz = option.triz ? @ui.paint(" [TRIZ #{option.triz}]", :gray) : ""
        @ui.say("  #{i + 1}) #{@ui.paint(option.label, :bold)}#{triz} — #{option.description}")
      end
      @ui.choose("Seçimin (1-#{options.size}): ", options)
    end

    def warn_other(option)
      return unless option.other?

      @ui.say(@ui.paint("  ⚠ Fail-closed: seçeneklerde doğru cevap yok dedin. Uydurma bir eşleşme yerine " \
                        "genel TRIZ sepetiyle devam ediliyor; karnede modelin ne dediğine bak.", :yellow))
    end

    def async_decide(state, questions)
      Thread.new do
        Thread.current.report_on_exception = false
        @client.decide(state:, questions:)
      end
    end

    def improve_question
      Question.new(
        id: IMPROVE_Q,
        instructions: "Which software engineering problem should be improved first, given the developer's intent? " \
                      "Choose 'other' if none of the options fit.",
        options: Catalog::PROBLEMS
      )
    end

    def worsen_question
      Question.new(
        id: WORSEN_Q,
        instructions: "TRIZ contradiction: while solving the developer's main problem, which parameter is most likely " \
                      "to get worse? Choose 'other' if none fit.",
        options: Catalog::CONTRADICTIONS
      )
    end

    def solution_question(candidates)
      Question.new(
        id: SOLUTION_Q,
        instructions: "Which TRIZ-inspired software engineering solution best resolves this contradiction " \
                      "(improves the problem without worsening the other parameter)? Choose 'other' if none fit.",
        options: candidates
      )
    end

    def solution_state(intent, improve, worsen)
      "Developer intent: #{intent}\nImproving: #{improve.label} (#{improve.description})\n" \
        "Getting worse (contradiction): #{worsen.label} (#{worsen.description})"
    end

    def session_summary
      return if @summaries.empty?

      @ui.say(@ui.paint("\n════════ OTURUM ÖZETİ ════════", :magenta, :bold))
      @ui.table(%w[Tur Niyet Net Rozet],
                @summaries.map { |s| [s.round.to_s, s.intent[0, 40], s.net.to_s, s.badge] })
      best = @summaries.max_by(&:net)
      @ui.say("En iyi tur: #{best.round} (net #{best.net}). Toplam XP #{@xp} → Seviye #{Scorer.level_for(@xp)}")
    end
  end
end
