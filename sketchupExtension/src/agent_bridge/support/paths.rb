# frozen_string_literal: true

module AgentBridge
  module Support
    # Checks on file paths that come from the client, before SketchUp reads
    # or writes them.
    module Paths
      module_function

      # \\server\share\..., //server/share/..., \/server/share/... or
      # \\?\UNC\...: on Windows, merely opening such a path sends the user's
      # network credentials to that server. Only text is looked at, so it is
      # safe to call before anything touches the file system.
      def network?(path)
        [path.to_s, expanded(path)].compact.any? { |form| form.tr('\\', '/').start_with?('//') }
      end

      def expanded(path)
        File.expand_path(path)
      rescue ArgumentError
        nil
      end

      # Whether `path` (which may not exist yet) lies inside one of `roots`,
      # once ".." and symbolic links are resolved on both sides. Compared
      # without case, as macOS and Windows file systems are.
      def inside?(path, roots)
        target = real(path)
        return false unless target

        target = target.downcase
        roots.compact.map { |root| real(root) }.compact.any? do |root|
          base = root.downcase.chomp('/')
          target == base || target.start_with?("#{base}/")
        end
      end

      # The real path of the deepest part of `path` that exists, followed by
      # the parts that don't exist yet; nil when it cannot be resolved. A
      # symbolic link counts as existing even if it points nowhere, so a
      # dangling link fails to resolve instead of being written through.
      def real(path)
        existing = File.expand_path(path)
        missing = []
        until File.exist?(existing) || File.symlink?(existing)
          parent = File.dirname(existing)
          return nil if parent == existing

          missing.unshift(File.basename(existing))
          existing = parent
        end
        File.join(File.realpath(existing), *missing)
      rescue SystemCallError, ArgumentError
        nil
      end
    end
  end
end
