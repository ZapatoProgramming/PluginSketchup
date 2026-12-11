# frozen_string_literal: true

require 'base64'
require 'fileutils'
require 'tmpdir'
require_relative 'base'
require_relative '../support/paths'

module AgentBridge
  module Commands
    # Renders the view to PNG so the agent can see the result.
    class Capture < Base
      desc 'Render the current view to a PNG and return it base64-encoded. With save_path ' \
           '(a .png path) the file is also kept there; otherwise it is deleted after reading. ' \
           'show_tags and hide_tags change tag visibility for this capture only; the model is left ' \
           'as it was. For a before/after pair in the same view, capture twice without moving the ' \
           'camera: once hiding the tag of the new work, once showing it. save_path must be inside ' \
           'the user\'s home folder, the model\'s folder or the temporary folder.'
      param :width, :integer, default: 1280, min: 16, max: 8192
      param :height, :integer, default: 720, min: 16, max: 8192
      param :transparent, :boolean, default: false
      param :save_path, :string, optional: true
      param :show_tags, :strings, optional: true
      param :hide_tags, :strings, optional: true
      def capture_view(width:, height:, transparent:, save_path:, show_tags:, hide_tags:)
        path = save_path ? checked_save_path(save_path) : temporary_path
        png = with_tags(show_tags || [], hide_tags || []) { render(path, width, height, transparent) }
        { mime: 'image/png', width: width, height: height, base64: Base64.strict_encode64(png), path: save_path && path }
      ensure
        File.delete(path) if save_path.nil? && path && File.exist?(path)
      end

      private

      # Changes tag visibility for the block only: each tag gets its previous
      # visibility back, and the operation around it is aborted so the undo
      # history keeps nothing either.
      def with_tags(shown, hidden)
        return yield if shown.empty? && hidden.empty?

        show = shown.map { |name| find_tag!(name) }
        hide = hidden.map { |name| find_tag!(name) }
        invalid!('a tag cannot be both shown and hidden', tags: (show & hide).map(&:name)) unless (show & hide).empty?

        before = (show + hide).to_h { |tag| [tag, tag.visible?] }
        model.start_operation('Agent: capture_view', true)
        begin
          show.each { |tag| tag.visible = true }
          hide.each { |tag| tag.visible = false }
          yield
        ensure
          before.each { |tag, visible| tag.visible = visible }
          model.abort_operation
        end
      end

      def render(path, width, height, transparent)
        FileUtils.mkdir_p(File.dirname(path))
        view = model.active_view
        view.refresh
        written = view.write_image(filename: path, width: width, height: height,
                                   antialias: true, transparent: transparent)
        fail!('SketchUp could not write the image') unless written && File.exist?(path)

        File.binread(path)
      end

      def checked_save_path(save_path)
        invalid!('save_path must end in .png', param: 'save_path') unless File.extname(save_path).casecmp('.png').zero?
        invalid!('save_path cannot be a network path', param: 'save_path') if Support::Paths.network?(save_path)

        path = File.expand_path(save_path)
        roots = capture_roots
        return path if Support::Paths.inside?(path, roots)

        invalid!("save_path must be inside one of these folders: #{roots.join(', ')}", param: 'save_path', allowed: roots)
      end

      # Where captures may be written: the user's home, the model's folder
      # (which may sit on another drive) and the temporary folder.
      def capture_roots
        model_path = model.path.to_s
        [Dir.home, model_path.empty? ? nil : File.dirname(model_path), Dir.tmpdir].compact.uniq
      end

      def temporary_path
        File.join(Dir.tmpdir, 'agent_bridge', "capture-#{Time.now.strftime('%Y%m%d-%H%M%S-%L')}.png")
      end
    end
  end
end
