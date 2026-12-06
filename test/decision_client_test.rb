# frozen_string_literal: true

require_relative "test_helper"

class DecisionClientTest < Minitest::Test
  include TestSupport

  SOL = Yenilik::Catalog::SOLUTIONS

  def question
    Yenilik::Question.new(id: "solution", instructions: "Pick one", options: SOL.first(3) + [Yenilik::Catalog::OTHER])
  end

  def client(transport)
    Yenilik::DecisionClient.new(api_key: "test-key", model: "typesafe/jev-1.14", transport:, clock: fake_clock)
  end

  # OpenRouter Decisions API'nin belgelenmiş "choice" cevap şekli
  def ok_body
    JSON.generate(
      "id" => "gen-dec-1", "model" => "typesafe/jev-1.14-20261001", "provider" => "TypeSafe",
      "answers" => {
        "solution" => {
          "type" => "choice", "choice" => "caching", "confidence" => 0.8,
          "probabilities" => { "caching" => 0.80, "parallelization" => 0.15, "staged_validation" => 0.03,
                               "other" => 0.02, "hallucinated" => 0.5 }
        }
      },
      "usage" => { "input_tokens" => 300, "output_tokens" => 0, "cost" => 0.00001 }
    )
  end

  def test_builds_request_with_bearer_auth_and_choice_criteria
    transport = FakeTransport.new(body: ok_body)
    client(transport).decide(state: "Uygulamam yavaş", questions: [question])

    request = transport.requests.fetch(0)
    assert_equal "Bearer test-key", request.dig(:headers, "Authorization")
    assert_equal "/api/alpha/decisions", request.fetch(:uri).path
    body = request.fetch(:body)
    assert_equal "typesafe/jev-1.14", body.fetch("model")
    assert_equal "Uygulamam yavaş", body.fetch("state")
    assert_equal "choice", body.dig("questions", "solution", "type")
    assert_equal %w[caching parallelization staged_validation other], body.dig("questions", "solution", "criteria").keys
  end

  def test_parses_probabilities_and_latency
    decision = client(FakeTransport.new(body: ok_body)).decide(state: "x", questions: [question]).fetch("solution")

    assert_equal :caching, decision.top.key
    assert_in_delta 0.80, decision.top_probability
    assert_equal :parallelization, decision.runner_up.key
    assert_equal 120.0, decision.latency_ms
    refute(decision.probabilities.keys.any? { |o| o.key.to_s == "hallucinated" }, "bilinmeyen etiket yok sayılır")
  end

  def test_refusal_answer_becomes_refused_decision
    body = JSON.generate("answers" => { "solution" => { "type" => "refusal" } }, "usage" => {})
    decision = client(FakeTransport.new(body:)).decide(state: "x", questions: [question]).fetch("solution")
    assert decision.refused?
    assert Yenilik::Scorer.fail_closed?(decision)
  end

  def test_missing_probabilities_falls_back_to_choice_confidence
    body = JSON.generate("answers" => { "solution" => { "type" => "choice", "choice" => "parallelization", "confidence" => 0.6 } })
    decision = client(FakeTransport.new(body:)).decide(state: "x", questions: [question]).fetch("solution")
    assert_equal :parallelization, decision.top.key
    assert_in_delta 0.6, decision.top_probability
  end

  def test_http_error_raises_with_api_message
    body = JSON.generate("error" => { "code" => 402, "message" => "Insufficient credits" })
    error = assert_raises(Yenilik::DecisionClient::Error) do
      client(FakeTransport.new(status: 402, body:)).decide(state: "x", questions: [question])
    end
    assert_match(/402/, error.message)
    assert_match(/Insufficient credits/, error.message)
  end

  def test_invalid_json_raises
    assert_raises(Yenilik::DecisionClient::Error) do
      client(FakeTransport.new(body: "<html>bad gateway</html>")).decide(state: "x", questions: [question])
    end
  end

  def test_from_env_requires_key_and_reads_overrides
    assert_raises(KeyError) { Yenilik::DecisionClient.from_env({}, transport: FakeTransport.new) }

    env = { "OPENROUTER_API_KEY" => "k", "JEV_MODEL" => "~typesafe/jev-latest" }
    assert_equal "~typesafe/jev-latest", Yenilik::DecisionClient.from_env(env, transport: FakeTransport.new).model
  end

  def test_blank_key_rejected
    assert_raises(ArgumentError) { Yenilik::DecisionClient.new(api_key: "  ", transport: FakeTransport.new) }
  end
end
