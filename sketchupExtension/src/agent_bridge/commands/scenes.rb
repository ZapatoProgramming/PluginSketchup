# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Scenes (pages in the Ruby API).
    class Scenes < Base
      desc 'All scenes, marking the one currently selected, with the tags each one hides ' \
           '(hidden_tags is null when the scene does not save tag visibility).'
      def list_scenes
        { scenes: model.pages.map { |page| scene_info(page) } }
      end

      desc 'Create a scene that captures the current view (camera, style, visible tags). The scene ' \
           'keeps the tag visibility of this moment: hidden_tags lists the tags it hides, so check ' \
           'with list_tags first that none is hidden only for temporary work.'
      mutates
      param :name, :string
      proposal_param
      def create_scene(name:, proposal:)
        invalid!("scene already exists: #{name}", name: name) if model.pages[name]

        page = model.pages.add(name)
        { scene: scene_info(mark_proposal(page, proposal)) }
      end

      desc 'Update an existing scene without deleting it. camera, tags and style store the current ' \
           'camera, tag visibility and style in the scene; show_tags and hide_tags change only those ' \
           'tags in the scene, leaving the model\'s current visibility alone; new_name renames it.'
      mutates
      param :name, :string
      param :camera, :boolean, default: false
      param :tags, :boolean, default: false
      param :style, :boolean, default: false
      param :show_tags, :strings, optional: true
      param :hide_tags, :strings, optional: true
      param :new_name, :string, optional: true
      def update_scene(name:, camera:, tags:, style:, show_tags:, hide_tags:, new_name:)
        page = find_scene!(name)
        shown = (show_tags || []).map { |tag| find_tag!(tag) }
        hidden = (hide_tags || []).map { |tag| find_tag!(tag) }
        invalid!('a tag cannot be both shown and hidden', tags: (shown & hidden).map(&:name)) unless (shown & hidden).empty?
        rename_check!(page, new_name)

        store_current(page, camera: camera, tags: tags, style: style)
        unless shown.empty? && hidden.empty?
          page.use_hidden_layers = true
          shown.each { |tag| page.set_visibility(tag, true) }
          hidden.each { |tag| page.set_visibility(tag, false) }
        end
        page.name = new_name if new_name
        { scene: scene_info(page) }
      end

      desc 'Switch to a scene.'
      param :name, :string
      def activate_scene(name:)
        model.pages.selected_page = find_scene!(name)
        { scene: { name: name } }
      end

      desc 'Delete a scene.'
      mutates
      param :name, :string
      def delete_scene(name:)
        model.pages.erase(find_scene!(name))
        { deleted: name }
      end

      private

      def scene_info(page)
        selected = model.pages.selected_page
        proposal = Support::Proposals.of(page)
        info = {
          name: page.name,
          selected: !selected.nil? && page.name == selected.name,
          hidden_tags: page.use_hidden_layers? ? page.layers.map(&:name) : nil
        }
        proposal ? info.merge(proposal: proposal) : info
      end

      def rename_check!(page, new_name)
        return if new_name.nil? || new_name == page.name

        invalid!("scene already exists: #{new_name}", name: new_name) if model.pages[new_name]
      end

      # Page#update takes the current view for the properties in `flags`.
      def store_current(page, camera:, tags:, style:)
        flags = 0
        flags |= page_flag(:PAGE_USE_CAMERA, 1) if camera
        flags |= page_flag(:PAGE_USE_LAYER_VISIBILITY, 32) if tags
        flags |= page_flag(:PAGE_USE_RENDERING_OPTIONS, 2) if style
        return if flags.zero?

        page.use_camera = true if camera
        page.use_hidden_layers = true if tags
        page.use_rendering_options = true if style
        page.update(flags)
      end

      # SketchUp's PAGE_USE_* constants, with their documented values as a
      # fallback.
      def page_flag(name, value)
        Object.const_defined?(name) ? Object.const_get(name) : value
      end
    end
  end
end
