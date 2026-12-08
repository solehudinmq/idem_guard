# frozen_string_literal: true

if defined?(::Rails::Railtie)
  module IdemGuard
    class Railtie < ::Rails::Railtie
      # Sets the service name from the Rails application unless it is already configured.
      initializer "idem_guard.configure_service_name" do
        ENV["SERVICE_NAME"] ||= ::Rails.application.class.module_parent_name.underscore
      end

      # Adds the IdemGuard middleware to the Rails application's middleware stack.
      #
      # @param app [Rails::Application] the Rails application being initialized
      initializer "idem_guard.insert_middleware" do |app|
        app.middleware.use IdemGuard::Middleware
      end
    end
  end
end