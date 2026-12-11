# frozen_string_literal: true

module AgentBridge
  # Wires the layers together inside SketchUp: builds the dispatcher, runs
  # the server from a UI timer and owns the Extensions menu.
  module App
    TICK_INTERVAL = 0.05 # seconds
    MENU_TITLE = 'Agent Bridge'

    COMMAND_GROUPS = [
      Commands::System,
      Commands::ModelInfo, Commands::Selection, Commands::Query,
      Commands::Drawing,
      Commands::Modeling, Commands::Transform, Commands::Editing, Commands::Solids,
      Commands::Grouping, Commands::Tags, Commands::Materials, Commands::Scenes,
      Commands::Relations, Commands::Versions,
      Commands::Camera, Commands::Capture
    ].freeze

    # Stops the server when SketchUp quits.
    class QuitObserver < Sketchup::AppObserver
      def onQuit
        App.stop_server
      end
    end

    class << self
      def boot
        setup_menu
        Sketchup.add_observer(QuitObserver.new)
        start_server if Settings.autostart?
      end

      def logger
        @logger ||= Logger.new
      end

      def registry
        @registry ||= COMMAND_GROUPS.each_with_object(Dispatch::Registry.new) do |group, registry|
          registry.register(group)
        end
      end

      # @param units [String, nil] fixed protocol unit; nil reads the
      #   setting on every request, so changing it needs no restart
      def build_dispatcher(units: nil)
        context_factory = lambda do
          Support::Context.new(units: Support::Units.new(units || Settings.units), registry: registry)
        end
        Dispatch::Dispatcher.new(registry, context_factory)
      end

      def server_running?
        !@server.nil? && @server.running?
      end

      # @return [Boolean] whether the server is listening
      def start_server
        return true if server_running?

        handler = Protocol::Handler.new(build_dispatcher, logger: logger)
        @server = Transport::Server.new(handler: handler, logger: logger, port: Settings.port)
        @server.start
        @timer = UI.start_timer(TICK_INTERVAL, true) { tick }
        logger.info("listening on #{Transport::Server::HOST}:#{@server.port}")
        true
      rescue SystemCallError => e
        @server = nil
        UI.messagebox("Agent Bridge no pudo abrir el puerto #{Settings.port}.\n\n#{e.message}")
        false
      end

      def stop_server
        UI.stop_timer(@timer) if @timer
        @timer = nil
        return unless @server

        @server.stop
        @server = nil
        logger.info('server stopped')
      end

      def restart_server
        stop_server
        start_server
      end

      def setup_menu
        menu = UI.menu('Extensions').add_submenu(MENU_TITLE)
        add_item(menu, 'Iniciar servidor', proc { server_running? ? MF_GRAYED : MF_ENABLED }) { start_server }
        add_item(menu, 'Detener servidor', proc { server_running? ? MF_ENABLED : MF_GRAYED }) { stop_server }
        menu.add_separator
        menu.add_item('Puerto…') { prompt_port }
        menu.add_item('Unidades…') { prompt_units }
        add_item(menu, 'Iniciar automáticamente', proc { Settings.autostart? ? MF_CHECKED : MF_UNCHECKED }) do
          Settings.autostart = !Settings.autostart?
        end
        menu.add_separator
        menu.add_item('Estado') { show_status }
      end

      private

      def tick
        @server.tick if @server
      rescue StandardError => e
        logger.error("tick failed: #{e.class}: #{e.message}")
      end

      def add_item(menu, title, validation, &action)
        item = menu.add_item(title, &action)
        menu.set_validation_proc(item, &validation)
        item
      end

      def prompt_port
        input = UI.inputbox(['Puerto'], [Settings.port], MENU_TITLE)
        return unless input

        port = input.first.to_i
        unless Settings::PORT_RANGE.cover?(port)
          return UI.messagebox("El puerto debe estar entre #{Settings::PORT_RANGE.min} y #{Settings::PORT_RANGE.max}.")
        end

        Settings.port = port
        restart_server if server_running?
      end

      def prompt_units
        names = Support::Units.names
        input = UI.inputbox(['Unidad para números sin unidad'], [Settings.units], [names.join('|')], MENU_TITLE)
        Settings.units = input.first if input
      end

      def show_status
        if server_running?
          UI.messagebox(
            "Servidor activo en #{Transport::Server::HOST}:#{@server.port}\n" \
            "Conexiones: #{@server.connection_count}\n" \
            "Unidad por defecto: #{Settings.units}"
          )
        else
          UI.messagebox("Servidor detenido.\nPuerto configurado: #{Settings.port}")
        end
      end
    end
  end
end
