# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Read and replace SketchUp's selection. Entity params arrive as entities.
    class Selection < Base
      desc 'Entities currently selected in SketchUp.'
      param :limit, :integer, default: 100, min: 1
      def get_selection(limit:)
        selected = model.selection.to_a
        { total: selected.size, entities: serialize_all(selected.first(limit)) }
      end

      desc 'Replace the selection with the given entities. An empty list clears it.'
      param :ids, :entity_ids, kind: :drawing, min: 0
      def set_selection(ids:)
        selection = model.selection
        selection.clear
        selection.add(ids) unless ids.empty?
        { count: selection.size }
      end
    end
  end
end
