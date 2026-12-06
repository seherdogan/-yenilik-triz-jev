#!/usr/bin/env ruby
# frozen_string_literal: true

# Yazılım Mühendisliği için Yenilik Algoritması (TRIZ + System 1 karar modeli)
# Çalıştırma: OPENROUTER_API_KEY=... ruby yenilik.rb

require_relative "lib/yenilik"

$stdout.set_encoding(Encoding::UTF_8)

begin
  client = Yenilik::DecisionClient.from_env
rescue KeyError
  warn "HATA: OPENROUTER_API_KEY ortam değişkeni tanımlı değil."
  warn "Karar modeli olmadan oyun oynanamaz (fail-closed; rastgele karar üretilmez)."
  warn "Anahtar al: https://openrouter.ai/keys  →  export OPENROUTER_API_KEY=sk-or-..."
  exit 1
end

Yenilik::CLI.new(client:).run
