# frozen_string_literal: true

require_relative 'test_helper'

class TestPolygonOffset < Minitest::Test
  Offset = AgentBridge::Support::PolygonOffset

  SQUARE = [[0, 0], [10, 0], [10, 10], [0, 10]].freeze
  L_SHAPE = [[0, 0], [4, 0], [4, 2], [2, 2], [2, 4], [0, 4]].freeze

  def assert_points(expected, actual)
    assert_equal expected.size, actual.size
    expected.zip(actual).each do |(ex, ey), (ax, ay)|
      assert_in_delta ex, ax, 1e-9
      assert_in_delta ey, ay, 1e-9
    end
  end

  def test_positive_distance_shrinks_a_counter_clockwise_square
    assert_points [[1, 1], [9, 1], [9, 9], [1, 9]], Offset.offset(SQUARE, 1)
  end

  def test_positive_distance_shrinks_a_clockwise_square_too
    assert_points [[1, 9], [9, 9], [9, 1], [1, 1]], Offset.offset(SQUARE.reverse, 1)
  end

  def test_negative_distance_grows
    assert_points [[-1, -1], [11, -1], [11, 11], [-1, 11]], Offset.offset(SQUARE, -1)
  end

  def test_concave_l_shape
    expected = [[0.5, 0.5], [3.5, 0.5], [3.5, 1.5], [1.5, 1.5], [1.5, 3.5], [0.5, 3.5]]

    assert_points expected, Offset.offset(L_SHAPE, 0.5)
  end

  def test_collapsing_offset_is_degenerate
    assert_raises(Offset::Degenerate) { Offset.offset(SQUARE, 5) }
    assert_raises(Offset::Degenerate) { Offset.offset(SQUARE, 6) }
  end

  def test_offset_wider_than_an_arm_is_degenerate
    assert_raises(Offset::Degenerate) { Offset.offset(L_SHAPE, 1.5) }
  end

  def test_closing_notch_is_degenerate
    # A 1-wide notch cut from the top edge: growing by 1 makes its walls cross.
    notch = [[0, 0], [10, 0], [10, 10], [5.5, 10], [5.5, 5], [4.5, 5], [4.5, 10], [0, 10]]

    assert_raises(Offset::Degenerate) { Offset.offset(notch, -1) }
  end

  def test_collinear_vertex_is_kept_without_nan
    with_midpoint = [[0, 0], [5, 0], [10, 0], [10, 10], [0, 10]]

    assert_points [[1, 1], [5, 1], [9, 1], [9, 9], [1, 9]], Offset.offset(with_midpoint, 1)
  end

  def test_zero_area_polygon_is_degenerate
    assert_raises(Offset::Degenerate) { Offset.offset([[0, 0], [1, 0], [2, 0]], 1) }
  end

  def test_signed_area
    assert_in_delta 100.0, Offset.signed_area(SQUARE), 1e-9
    assert_in_delta(-100.0, Offset.signed_area(SQUARE.reverse), 1e-9)
  end

  def test_self_intersecting_detects_a_bow_tie
    assert Offset.self_intersecting?([[0, 0], [10, 10], [10, 0], [0, 10]])
    refute Offset.self_intersecting?(SQUARE)
  end

  def test_polygons_intersect
    inner = [[2, 2], [8, 2], [8, 8], [2, 8]]
    crossing = [[5, 5], [15, 5], [15, 15], [5, 15]]

    refute Offset.polygons_intersect?(SQUARE, inner)
    assert Offset.polygons_intersect?(SQUARE, crossing)
  end
end
