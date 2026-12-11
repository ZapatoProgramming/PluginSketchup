# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Solid-color materials and painting.
    class Materials < Base
      desc 'All materials with color, opacity (alpha 0-1) and whether they use a texture.'
      def list_materials
        { materials: model.materials.map { |material| material_info(material) } }
      end

      desc 'Create a solid-color material. alpha is the opacity, from 0 (invisible) to 1 (opaque).'
      mutates
      param :name, :string
      param :color, :color
      param :alpha, :number, default: 1.0, min: 0, max: 1
      def create_material(name:, color:, alpha:)
        invalid!("material already exists: #{name}", name: name) if model.materials[name]

        material = model.materials.add(name)
        material.color = color
        material.alpha = alpha
        { material: material_info(material) }
      end

      desc 'Paint entities with a material, or remove it: material null returns them to Default. ' \
           'On faces, side picks front, back or both; groups, components and edges take it as a whole. ' \
           'Only paint when the user asked for materials or colors.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :material, :string, nullable: true
      param :side, :enum, values: %w[front back both], default: 'front'
      def apply_material(ids:, material:, side:)
        paint = material && find_material!(material)
        ids.each { |entity| apply(entity, paint, side) }
        { count: ids.size, material: paint && paint.name }
      end

      private

      def apply(entity, material, side)
        unless entity.is_a?(Sketchup::Face)
          entity.material = material
          return
        end
        entity.material = material unless side == 'back'
        entity.back_material = material unless side == 'front'
      end

      def material_info(material)
        {
          name: material.name,
          color: serializer.color(material.color),
          alpha: material.alpha.round(Support::Units::PRECISION),
          textured: !material.texture.nil?
        }
      end
    end
  end
end
