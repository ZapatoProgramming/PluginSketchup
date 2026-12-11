# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Camera, standard views and zoom. Camera changes are not undo steps.
    class Camera < Base
      # View name => [direction from target to eye, up vector].
      STANDARD_VIEWS = {
        'iso' => [[1, -1, 1], [0, 0, 1]],
        'top' => [[0, 0, 1], [0, 1, 0]],
        'bottom' => [[0, 0, -1], [0, 1, 0]],
        'front' => [[0, -1, 0], [0, 0, 1]],
        'back' => [[0, 1, 0], [0, 0, 1]],
        'left' => [[-1, 0, 0], [0, 0, 1]],
        'right' => [[1, 0, 0], [0, 0, 1]]
      }.freeze

      MIN_VIEW_DISTANCE = 1_000 # inches, so an empty model still gets a sensible camera

      desc 'Current camera: eye, target, up, projection and field of view (degrees).'
      def get_camera
        camera_result
      end

      desc 'Place the camera. fov (degrees) only applies to perspective cameras; ' \
           'perspective: false switches to parallel projection.'
      param :eye, :point
      param :target, :point
      param :up, :vector, default: [0, 0, 1]
      param :fov, :number, optional: true, min: 1, max: 120
      param :perspective, :boolean, optional: true
      def set_camera(eye:, target:, up:, fov:, perspective:)
        invalid!('eye and target must be different points') if eye == target

        camera = Sketchup::Camera.new(eye, target, usable_up(eye, target, up))
        camera.perspective = perspective unless perspective.nil?
        camera.fov = fov if fov && camera.perspective?
        active_view.camera = camera
        camera_result
      end

      desc 'Look at the model from a standard view (iso, top, bottom, front, back, left, right), ' \
           'then zoom to fit everything unless zoom_extents is false.'
      param :view, :enum, values: STANDARD_VIEWS.keys
      param :zoom_extents, :boolean, default: true
      def set_standard_view(view:, zoom_extents:)
        direction, up = STANDARD_VIEWS.fetch(view)
        bounds = model.bounds
        target = bounds.empty? ? ORIGIN : bounds.center
        offset = Geom::Vector3d.new(*direction)
        offset.length = [bounds.diagonal.to_f, MIN_VIEW_DISTANCE].max

        camera = Sketchup::Camera.new(target.offset(offset), target, Geom::Vector3d.new(*up))
        camera.perspective = active_view.camera.perspective?
        active_view.camera = camera
        active_view.zoom_extents if zoom_extents
        camera_result
      end

      desc 'Zoom to fit the whole model.'
      def zoom_extents
        active_view.zoom_extents
        camera_result
      end

      desc 'Zoom to fit the given entities.'
      param :ids, :entity_ids, kind: :drawing
      def zoom_to_entities(ids:)
        active_view.zoom(ids)
        camera_result
      end

      private

      def active_view
        model.active_view
      end

      def camera_result
        { camera: serializer.camera(active_view.camera) }
      end

      # SketchUp needs an up vector that is not parallel to the view direction.
      def usable_up(eye, target, up)
        direction = target - eye
        return up unless up.parallel?(direction)

        direction.parallel?(Y_AXIS) ? Z_AXIS : Y_AXIS
      end
    end
  end
end
