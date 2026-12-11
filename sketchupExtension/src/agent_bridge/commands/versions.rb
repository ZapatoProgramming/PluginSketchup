# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Design proposals: the groups, tags and scenes created with the same
    # proposal name, so a discarded version can be found and removed whole.
    class Versions < Base
      MAX_IDS = 200

      desc 'Design proposals in the model (from the proposal parameter of the tools that create ' \
           'groups, components, tags and scenes). For each one: its pieces and how many show, ' \
           'visibility (visible, hidden, partial or empty), the ids of its pieces, its tags with ' \
           'their visibility, and its scenes.'
      def list_proposals
        found = Hash.new { |hash, name| hash[name] = { pieces: [], shown: 0, tags: [], scenes: [] } }
        each_piece do |entity, shown, name|
          found[name][:pieces] << entity.persistent_id
          found[name][:shown] += 1 if shown
        end
        model.layers.each { |tag| (name = mark(tag)) && found[name][:tags] << { name: tag.name, visible: tag.visible? } }
        model.pages.each { |page| (name = mark(page)) && found[name][:scenes] << page.name }
        { proposals: found.sort_by(&:first).map { |name, entry| proposal_info(name, entry) } }
      end

      desc 'Delete a discarded design proposal in one step: every group and component instance ' \
           'marked with it (at any depth), its tags and its scenes. Component definitions left with ' \
           'no instances go too. Anything else on its tags (from another proposal or the existing ' \
           'model) moves to Untagged: moved_to_untagged counts it, so review it. Ask the user first. ' \
           'One undo step.'
      mutates
      param :name, :string
      def purge_proposal(name:)
        pieces = []
        each_piece { |entity, _shown, proposal| pieces << entity if proposal == name }
        pieces.uniq!
        tags = model.layers.select { |tag| mark(tag) == name }
        scenes = model.pages.select { |page| mark(page) == name }
        not_found!('proposal', name) if pieces.empty? && tags.empty? && scenes.empty?

        ids = pieces.map(&:persistent_id)
        definitions = pieces.grep(Sketchup::ComponentInstance).map(&:definition).uniq
        pieces.reverse_each { |entity| entity.erase! if entity.valid? } # inner pieces first
        removed = definitions.count { |definition| remove_unused(definition) }
        tag_names = tags.map(&:name)
        moved = remove_tags(tags)
        scene_names = scenes.map(&:name)
        scenes.each { |page| model.pages.erase(page) }
        {
          purged: name, deleted_ids: ids, tags: tag_names, scenes: scene_names,
          definitions_removed: removed, moved_to_untagged: moved
        }
      end

      private

      def mark(entity)
        Support::Proposals.of(entity)
      end

      # Each marked piece once, whether it shows, and its proposal.
      def each_piece
        seen = {}
        Support::Proposals.each_container(model.entities) do |entity, _world, shown|
          name = mark(entity)
          next unless name && !seen[entity]

          seen[entity] = true
          yield entity, shown, name
        end
      end

      def proposal_info(name, entry)
        count = entry[:pieces].size
        visibility = if count.zero? then 'empty'
                     elsif entry[:shown] == count then 'visible'
                     elsif entry[:shown].zero? then 'hidden'
                     else 'partial'
                     end
        {
          name: name, pieces: count, shown_pieces: entry[:shown], visibility: visibility,
          ids: entry[:pieces].first(MAX_IDS), tags: entry[:tags], scenes: entry[:scenes]
        }
      end

      def remove_unused(definition)
        return false unless definition.valid? && definition.instances.empty?

        model.definitions.remove(definition)
        true
      end

      # @return [Integer] entities that were still on the tags and moved to Untagged
      def remove_tags(tags)
        return 0 if tags.empty?

        model.active_layer = model.layers[0] if tags.include?(model.active_layer)
        moved = count_on(tags)
        tags.each { |tag| model.layers.remove(tag, false) }
        moved
      end

      def count_on(tags)
        wanted = tags.to_h { |tag| [tag, true] }
        in_use = model.definitions.reject { |definition| definition.image? || definition.instances.empty? }
        collections = [model.entities] + in_use.map(&:entities)
        collections.sum do |entities|
          entities.count { |entity| entity.is_a?(Sketchup::Drawingelement) && wanted[entity.layer] }
        end
      end
    end
  end
end
