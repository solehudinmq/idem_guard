# frozen_string_literal: true

if defined?(::Rails::Railtie)
  module IdemGuard
    class Railtie < ::Rails::Railtie
      initializer "idem_guard.configure_service_name" do
        ENV["SERVICE_NAME"] ||= ::Rails.application.class.module_parent_name.underscore
      end

      initializer "idem_guard.insert_middleware" do |app|
        app.middleware.use IdemGuard::Middleware
      end
    end
  end
end