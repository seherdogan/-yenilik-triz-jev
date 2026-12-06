# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "openssl"
require_relative "catalog"
require_relative "decision"

module Yenilik
  # Karar modeline sorulacak tek bir "choice" sorusu.
  Question = Data.define(:id, :instructions, :options)

  # System 1 karar modeli (TypeSafe Jev) istemcisi.
  # Varsayılan uç nokta: OpenRouter Decisions API (POST /api/alpha/decisions).
  # Metin üretmez; her seçeneğe olasılık döndürür.
  class DecisionClient
    class Error < StandardError; end

    DEFAULT_URL = "https://openrouter.ai/api/alpha/decisions"
    DEFAULT_MODEL = "typesafe/jev-1.14"

    # Gerçek ağ katmanı. Testlerde aynı arayüze sahip sahte bir nesne verilir.
    class NetHttpTransport
      def initialize(open_timeout: 5, read_timeout: 20)
        @open_timeout = open_timeout
        @read_timeout = read_timeout
      end

      # @return [Array(Integer, String)] HTTP durum kodu ve gövde
      def post(uri, headers, body)
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == "https"
        http.open_timeout = @open_timeout
        http.read_timeout = @read_timeout

        request = Net::HTTP::Post.new(uri)
        headers.each { |name, value| request[name] = value }
        request.body = body

        response = http.request(request)
        [response.code.to_i, response.body.to_s]
      end
    end

    # API anahtarı ASLA koda gömülmez: ENV.fetch ile okunur.
    def self.from_env(env = ENV, transport: NetHttpTransport.new)
      new(
        api_key: env.fetch("OPENROUTER_API_KEY"),
        model: env.fetch("JEV_MODEL", DEFAULT_MODEL),
        url: env.fetch("DECISIONS_URL", DEFAULT_URL),
        transport:
      )
    end

    attr_reader :model

    def initialize(api_key:, model: DEFAULT_MODEL, url: DEFAULT_URL, transport: NetHttpTransport.new,
                   clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) })
      raise ArgumentError, "API anahtarı boş olamaz" if api_key.to_s.strip.empty?

      @api_key = api_key
      @model = model
      @uri = URI(url)
      @transport = transport
      @clock = clock
    end

    # @param state [String] kullanıcının niyeti ve bağlamı
    # @param questions [Array<Question>]
    # @return [Hash{String => Decision}] soru kimliğine göre kararlar
    def decide(state:, questions:)
      body = JSON.generate(request_body(state:, questions:))
      started = @clock.call
      status, raw = @transport.post(@uri, headers, body)
      latency_ms = (@clock.call - started).round(1)

      payload = parse_json(raw)
      raise Error, error_message(status, payload) unless (200..299).cover?(status)

      questions.to_h { |question| [question.id, build_decision(question, payload, latency_ms)] }
    rescue SocketError, SystemCallError, Timeout::Error, IOError, OpenSSL::SSL::SSLError => e
      raise Error, "Karar modeline ulaşılamadı (#{e.class}): #{e.message}"
    end

    def request_body(state:, questions:)
      {
        model: @model,
        state: state,
        questions: questions.to_h do |question|
          [question.id, {
            type: "choice",
            instructions: question.instructions,
            criteria: question.options.to_h { |option| [option.api_key, "#{option.label}: #{option.description}"] }
          }]
        end
      }
    end

    private

    def headers
      {
        "Authorization" => "Bearer #{@api_key}",
        "Content-Type" => "application/json",
        "X-Title" => "yenilik.rb"
      }
    end

    def parse_json(raw)
      JSON.parse(raw)
    rescue JSON::ParserError
      raise Error, "Karar modeli geçersiz JSON döndürdü: #{raw.to_s[0, 120]}"
    end

    def error_message(status, payload)
      detail = payload.is_a?(Hash) ? payload.dig("error", "message") : nil
      "Karar modeli HTTP #{status} döndürdü: #{detail || 'ayrıntı yok'}"
    end

    def build_decision(question, payload, latency_ms)
      answer = payload.dig("answers", question.id)
      return Decision.new(question_id: question.id, latency_ms:, refused: true) if answer.nil?
      return Decision.new(question_id: question.id, latency_ms:, refused: true) if answer["type"] == "refusal"

      Decision.new(
        question_id: question.id,
        probabilities: probabilities_for(question, answer),
        confidence: answer["confidence"],
        latency_ms:,
        refused: false
      )
    end

    def probabilities_for(question, answer)
      raw = answer.fetch("probabilities", {})
      known = raw.filter_map do |label, prob|
        option = Catalog.from_api(question.options, label)
        [option, prob.to_f] if option && prob.is_a?(Numeric)
      end.to_h

      # Olasılık haritası gelmediyse seçilen etiketi güven değeriyle kullan.
      if known.empty?
        chosen = Catalog.from_api(question.options, answer["choice"].to_s)
        known[chosen] = (answer["confidence"] || 1.0).to_f if chosen
      end
      known
    end
  end
end
