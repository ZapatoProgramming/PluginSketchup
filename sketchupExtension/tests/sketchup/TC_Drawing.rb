# frozen_string_literal: true

require_relative 'test_helper'

class TC_Drawing < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
  end

  def test_rectangle_on_the_ground_faces_up
    face = rectangle(width: 4, height: '300cm')

    assert_equal [0.0, 0.0, 1.0], face['normal']
    assert_in_delta 12.0, face['area'], 1e-6
  end

  def test_rectangle_on_a_vertical_plane
    face = call('create_rectangle', origin: [0, 0, 0], width: 2, height: 1, normal: [0, -1, 0])['face']

    assert_equal [0.0, -1.0, 0.0], face['normal']
    assert_in_delta 2.0, face['area'], 1e-6
  end

  def test_create_line_through_three_points
    edges = call('create_line', points: [[0, 0, 0], [1, 0, 0], [1, 1, 0]])['edges']

    assert_equal 2, edges.size
  end

  def test_create_face_from_points
    result = call('create_face', points: [[0, 0, 0], [2, 0, 0], [2, 2, 0], [0, 2, 0]])

    assert_in_delta 4.0, result['face']['area'], 1e-6
    assert_equal 4, result['edges'].size
  end

  def test_circle_has_one_edge_per_segment
    result = call('create_circle', center: [0, 0, 0], radius: 1, segments: 24)

    assert_equal 24, result['edges'].size
    refute_nil result['face']
  end

  def test_circle_without_fill_has_no_face
    result = call('create_circle', center: [0, 0, 0], radius: 1, fill: false)

    assert_nil result['face']
    assert_equal 0, Sketchup.active_model.entities.grep(Sketchup::Face).size
  end

  def test_polygon_sides
    result = call('create_polygon', center: [0, 0, 0], radius: 1, sides: 6)

    assert_equal 6, result['edges'].size
  end

  def test_arc_segments
    result = call('create_arc', center: [0, 0, 0], radius: 1, start_angle: 0, end_angle: 90, segments: 12)

    assert_equal 12, result['edges'].size
  end

  def test_box_volume_and_group_origin
    group = call('create_box', origin: [1, 2, 0], width: 2, depth: 3, height: '400cm')['group']

    assert_in_delta 24.0, volume_in_cubic_meters(entity(group['id'])), 1e-6
    assert_equal [1.0, 2.0, 0.0], group['origin']
  end

  def test_loose_box_returns_six_faces
    faces = call('create_box', origin: [0, 0, 0], width: 1, depth: 1, height: 1, as_group: false)['faces']

    assert_equal 6, faces.size
  end

  def test_collinear_points_fail
    assert_raises(Protocol::OperationFailed) do
      call('create_face', points: [[0, 0, 0], [1, 0, 0], [2, 0, 0]])
    end
  end

  def test_zero_width_is_invalid
    assert_raises(Protocol::InvalidParams) { rectangle(width: 0) }
  end

  def test_failed_command_leaves_nothing_behind
    assert_raises(Protocol::OperationFailed) do
      call('create_face', points: [[0, 0, 0], [1, 0, 0], [2, 0, 0]])
    end

    assert_equal 0, Sketchup.active_model.entities.size
  end

  def test_create_extrusion_is_a_group
    result = call('create_extrusion', points: [[0, 0, 0], [2, 0, 0], [0, 2, 0]], distance: 3, name: 'Prisma')
    group = entity(result['group']['id'])

    assert_equal 'Prisma', group.name
    assert group.manifold?
    assert_in_delta 6.0, volume_in_cubic_meters(group), 1e-6
    assert_in_delta 3.0 * AgentBridgeTestHelper::INCHES_PER_METER, group.bounds.max.z, 1e-6
    assert_empty Sketchup.active_model.entities.grep(Sketchup::Face)
  end

  def test_create_slab_hangs_below_a_sloped_surface
    # 4 x 5 m in plan, rising 1 m along y: slope atan(1/5).
    points = [[0, 0, 3], [4, 0, 3], [4, 5, 4], [0, 5, 4]]
    result = call('create_slab', points: points, thickness: 0.2)
    group = entity(result['group']['id'])

    assert_in_delta Math.atan(1.0 / 5) * 180 / Math::PI, result['slope'], 0.01
    assert group.manifold?
    assert_in_delta 4 * Math.sqrt(26) * 0.2, volume_in_cubic_meters(group), 1e-6
    assert_in_delta 4.0 * AgentBridgeTestHelper::INCHES_PER_METER, group.bounds.max.z, 1e-6
  end

  def test_create_slab_rejects_a_vertical_surface
    assert_raises(Protocol::InvalidParams) do
      call('create_slab', points: [[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1]], thickness: 0.2)
    end
  end
end
