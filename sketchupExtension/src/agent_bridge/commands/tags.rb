# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Tags (called layers in the Ruby API). "Layer0" is SketchUp's "Untagged".
    class Tags < Base
      desc 'All tags with their visibility and color. "Layer0" is SketchUp\'s "Untagged".'
      def list_tags
        { tags: model.layers.map { |tag| tag_info(tag) } }
      end

      desc 'Create a tag.'
      mutates
      param :name, :string
      param :color, :color, optional: true
      param :visible, :boolean, default: true
      proposal_param
      def create_tag(name:, color:, visible:, proposal:)
        invalid!("tag already exists: #{name}", name: name) if model.layers[name]

        tag = model.layers.add(name)
        tag.color = color if color
        tag.visible = visible
        { tag: tag_info(mark_proposal(tag, proposal)) }
      end

      desc 'Assign a tag to entities.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :tag, :string
      def assign_tag(ids:, tag:)
        layer = find_tag!(tag)
        ids.each { |entity| entity.layer = layer }
        { count: ids.size }
      end

      desc 'Show or hide a tag.'
      mutates
      param :name, :string
      param :visible, :boolean
      def set_tag_visibility(name:, visible:)
        tag = find_tag!(name)
        tag.visible = visible
        { tag: tag_info(tag) }
      end

      desc 'Delete a tag. Its entities move to Untagged.'
      mutates
      param :name, :string
      def delete_tag(name:)
        tag = find_tag!(name)
        invalid!('the Untagged tag cannot be deleted') if tag.name == model.layers[0].name

        model.layers.remove(tag, false)
        { deleted: name }
      end

      private

      def tag_info(tag)
        proposal = Support::Proposals.of(tag)
        info = { name: tag.name, visible: tag.visible?, color: serializer.color(tag.color) }
        proposal ? info.merge(proposal: proposal) : info
      end
    end
  end
end
