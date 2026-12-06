# frozen_string_literal: true

require_relative "test_helper"

class ContradictionMatrixTest < Minitest::Test
  M = Yenilik::ContradictionMatrix
  C = Yenilik::Catalog

  def real_keys(options) = options.reject(&:other?).map(&:key)

  def test_every_problem_contradiction_pair_has_a_row
    real_keys(C::PROBLEMS).product(real_keys(C::CONTRADICTIONS)).each do |improve, worsen|
      assert M.known_pair?(improve:, worsen:), "eksik satır: #{improve} × #{worsen}"
    end
    assert_equal 25, M::MATRIX.size
  end

  def test_all_matrix_solutions_exist_in_catalog
    M::MATRIX.values.flatten.uniq.each do |key|
      refute_nil C.find(C::SOLUTIONS, key), "katalogda yok: #{key}"
    end
  end

  def test_rows_have_three_or_more_unique_candidates
    M::MATRIX.each do |pair, keys|
      assert_operator keys.size, :>=, 3, pair.inspect
      assert_equal keys.uniq, keys, pair.inspect
    end
  end

  def test_review_bottleneck_vs_mastery_starts_with_staged_validation
    candidates = M.candidates(improve: :review_bottleneck, worsen: :mastery)
    assert_equal :staged_validation, candidates.first.key
    assert candidates.last.other?, "her aday listesi 'diğer' ile biter (fail-closed)"
  end

  def test_other_falls_back_to_generic_triz_basket
    candidates = M.candidates(improve: :other, worsen: :complexity)
    assert_equal M::FALLBACK + [:other], candidates.map(&:key)
    refute M.known_pair?(improve: :other, worsen: :complexity)
  end

  def test_catalog_keys_are_symbols_and_unique
    [C::PROBLEMS, C::CONTRADICTIONS, C::SOLUTIONS].each do |options|
      assert(options.all? { |o| o.key.is_a?(Symbol) })
      assert_equal options.map(&:key).uniq.size, options.size
      assert options.last.other?
    end
  end

  def test_from_api_maps_strings_without_creating_symbols
    assert_equal :caching, C.from_api(C::SOLUTIONS, "caching").key
    assert_nil C.from_api(C::SOLUTIONS, "uydurma_secenek")
    assert_nil C.from_api(C::SOLUTIONS, :caching), "Symbol değil String beklenir"
  end
end
