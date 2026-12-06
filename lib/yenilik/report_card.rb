# frozen_string_literal: true

require_relative "scorer"

module Yenilik
  # Oyunlaştırılmış karne: satır satır yorum + tablo + hız ölçüm notu.
  class ReportCard
    # Ders notu referansı: System 2 generative LLM'in sayfalarca metin üretme süresi.
    LLM_REFERENCE_MS = (5_000..11_000)

    def initialize(ui)
      @ui = ui
    end

    def render(results, round:, total_xp:)
      @ui.say
      @ui.say(@ui.paint("════════════ KARNE — Tur #{round} ════════════", :magenta, :bold))
      results.each { |result| @ui.say(self.class.line_for(result, painter: @ui)) }
      @ui.say
      @ui.table(%w[Adım Sen Model(1.) Olasılık Model\ ms Sen\ ms Puan Ceza], results.map { |r| row_for(r) })
      render_totals(results, total_xp)
      render_speed_note(results)
    end

    # Örn: "Adım 3 (Çözüm): Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme).
    #       Sen Paralelleştirme dedin → 2 ceza puanı."
    def self.line_for(result, painter: nil)
      paint = ->(text, *styles) { painter ? painter.paint(text, *styles) : text }
      decision = result.decision
      head = "Adım #{result.step} (#{result.title}): "

      return head + paint.("Model bu soruyu yanıtlamayı reddetti (refusal) → fail-closed, puanlanmadı.", :yellow) if decision.nil? || decision.refused?

      model_part = "Model #{pct(decision.top_probability)} #{decision.top&.label} dedi"
      model_part += " (2. güçlü: #{pct(decision.runner_up_probability)} #{decision.runner_up.label})" if decision.runner_up
      user_part = "Sen #{result.user_choice.label} dedin → #{verdict(result)}"
      line = "#{head}#{model_part}. #{user_part}"

      color = { match: :green, miss: :red, uncertain: :yellow, user_other: :yellow }.fetch(result.status, :gray)
      out = paint.(line, color)
      out += "\n   " + paint.("⚠ #{warning_text(result)}", :yellow) if result.warning?
      out
    end

    def self.pct(prob) = "%#{(prob.to_f * 100).round}"

    def self.verdict(result)
      case result.status
      in :match then "isabet! +#{result.points} puan (refleks bonusu dahil)."
      in :uncertain then "ceza yok (fail-closed), +#{result.points} puan."
      in :user_other | :miss then "#{result.penalty} ceza puanı (+#{result.points} uyum puanı)."
      else "puanlanmadı."
      end
    end

    def self.warning_text(result)
      decision = result.decision
      case result.status
      in :refused
        "Model cevap vermedi; karar insan incelemesine bırakılmalı."
      in :uncertain if decision.top&.other?
        "Model en çok 'Diğer / hiçbiri' dedi: seçeneklerde doğru cevap olmayabilir. Problemi yeniden tanımla."
      in :uncertain
        "Modelin en yüksek olasılığı #{pct(decision.top_probability)} (< #{pct(Scorer::CONFIDENCE_THRESHOLD)}): karar belirsiz, ceza uygulanmadı."
      in :user_other
        "'Diğer' dedin ama model seçeneklerden birini güçlü buldu. Seçenek kümesini tekrar oku."
      else
        ""
      end
    end

    private

    def row_for(result)
      decision = result.decision
      model_top = decision&.top&.label || "—"
      [
        "#{result.step} #{result.title}",
        result.user_choice.label,
        model_top,
        decision ? self.class.pct(decision.probability_for(result.user_choice)) : "—",
        decision ? format("%.0f", decision.latency_ms) : "—",
        result.user_ms ? result.user_ms.to_s : "—",
        @ui.paint("+#{result.points}", :green),
        result.penalty.positive? ? @ui.paint("-#{result.penalty}", :red) : "0"
      ]
    end

    def render_totals(results, total_xp)
      net = Scorer.net_score(results)
      @ui.say("Uyum puanı: #{Scorer.total_points(results)}  |  Ceza: #{Scorer.total_penalty(results)} " \
              "(×#{Scorer::POINTS_PER_PENALTY})  |  " + @ui.paint("Net: #{net}", :bold))
      @ui.say("Tur rozeti: " + @ui.paint(Scorer.round_badge(results), :cyan, :bold))
      Scorer.special_badges(results).each { |badge| @ui.say("Ek rozet:   " + @ui.paint(badge, :cyan)) }
      @ui.say("Toplam XP: #{total_xp}  →  Seviye #{Scorer.level_for(total_xp)}")
    end

    def render_speed_note(results)
      # Aynı istekte sorulan sorular tek bir gecikmeyi paylaşır → istek başına bir ölçüm.
      latencies = results.filter_map { |r| r.decision&.latency_ms }.uniq
      return if latencies.empty?

      avg = latencies.sum / latencies.size
      user_times = results.filter_map(&:user_ms)
      low = (LLM_REFERENCE_MS.min / avg).round
      high = (LLM_REFERENCE_MS.max / avg).round

      @ui.say
      @ui.say(@ui.paint("⚡ HIZ ÖLÇÜM NOTU", :blue, :bold))
      @ui.say("  System 1 (Jev) istekleri: #{latencies.map { |ms| "#{ms.round} ms" }.join(', ')} " \
              "(ortalama #{avg.round} ms, en hızlı #{latencies.min.round} ms; ağ gidiş-dönüş dahil, istemci tarafı ölçüm).")
      @ui.say("  System 2 generative LLM referansı: #{LLM_REFERENCE_MS.min / 1000}–#{LLM_REFERENCE_MS.max / 1000} sn " \
              "(sayfalarca metin üretimi) → Jev bu turda ~#{low}–#{high} kat daha hızlı karar verdi.")
      unless user_times.empty?
        @ui.say("  Düşünce hızın (seçim başına ortalama): #{(user_times.sum / user_times.size).round} ms. " \
                "Model refleksle karar verdi; sen doğru yerde sabrettin mi?")
      end
    end
  end
end
