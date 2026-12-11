# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Overview of the open model.
    class ModelInfo < Base
      # Values of model.options['UnitsOptions']['LengthUnit'].
      MODEL_LENGTH_UNITS = { 0 => 'in', 1 => 'ft', 2 => 'mm', 3 => 'cm', 4 => 'm', 5 => 'yd' }.freeze

      desc 'Model summary: title, file path, the model display unit, the protocol unit, Pro status, ' \
           'entity counts in the active context, overall bounds and the active editing path.'
      def get_model_info
        {
          title: model.title,
          path: model.path.empty? ? nil : model.path,
          protocol_units: units.unit,
          model_units: MODEL_LENGTH_UNITS.fetch(model.options['UnitsOptions']['LengthUnit'], 'unknown'),
          is_pro: Sketchup.is_pro?,
          modified: model.modified?,
          counts: counts(active_entities),
          bounds: serializer.bounds(model.bounds),
          active_path: (model.active_path || []).map(&:persistent_id)
        }
      end

      private

      def counts(entities)
        {
          faces: entities.grep(Sketchup::Face).size,
          edges: entities.grep(Sketchup::Edge).size,
          groups: entities.grep(Sketchup::Group).size,
          component_instances: entities.grep(Sketchup::ComponentInstance).size
        }
      end
    end
  end
end
