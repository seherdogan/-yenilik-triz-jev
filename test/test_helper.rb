# frozen_string_literal: true

require "minitest/autorun"
require "json"
require "stringio"
require_relative "../lib/yenilik"

module TestSupport
  # Ağ yerine kaydedilmiş/sahte HTTP yanıtı döndüren transport.
  class FakeTransport
    attr_reader :requests

    def initialize(status: 200, body: "{}")
      @status = status
      @body = body
      @requests = []
    end

    def post(uri, headers, body)
      @requests << { uri:, headers:, body: JSON.parse(body) }
      [@status, @body]
    end
  end

  # Sabit saat: her çağrıda 120 ms ilerler.
  def fake_clock(step_ms: 120.0)
    now = 0.0
    -> { now += step_ms }
  end

  # CLI testleri için: soru kimliğine göre hazır olasılık dağılımı döndüren sahte istemci.
  class FakeClient
    attr_reader :model, :calls

    def initialize(distributions, latency_ms: 140.0)
      @distributions = distributions
      @latency_ms = latency_ms
      @model = "fake/jev"
      @calls = []
    end

    def decide(state:, questions:)
      @calls << { state:, questions: questions.map(&:id) }
      questions.to_h do |question|
        dist = @distributions.fetch(question.id)
        probabilities = dist.filter_map do |key, prob|
          option = Yenilik::Catalog.find(question.options, key)
          [option, prob] if option
        end.to_h
        [question.id, Yenilik::Decision.new(question_id: question.id, probabilities:, latency_ms: @latency_ms)]
      end
    end
  end

  def opt(options, key) = Yenilik::Catalog.fetch(options, key)

  def decision_for(options, dist, latency_ms: 100.0)
    Yenilik::Decision.new(
      question_id: "q",
      probabilities: dist.to_h { |key, prob| [opt(options, key), prob] },
      latency_ms:
    )
  end
end
