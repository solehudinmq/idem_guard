# frozen_string_literal: true

require_relative "lib/idem_guard/version"

Gem::Specification.new do |spec|
  spec.name = "idem_guard"
  spec.version = IdemGuard::VERSION
  spec.authors = ["solehudinmq"]
  spec.email = ["solehudinmq@gmail.com"]

  spec.summary = "Distributed idempotency gem for Ruby and microservices."
  spec.description = "Provides atomic Redis locking, separate lock/result TTLs, payload fingerprinting, and Rack middleware for idempotent operations."
  spec.homepage = "https://github.com/solehudinmq/idem_guard"
  spec.required_ruby_version = ">= 3.0.0"
  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  # Uncomment the line below to require MFA for gem pushes.
  # This helps protect your gem from supply chain attacks by ensuring
  # no one can publish a new version without multi-factor authentication.
  # See: https://guides.rubygems.org/mfa-requirement-opt-in/
  # spec.metadata["rubygems_mfa_required"] = "true"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .rspec spec/ .github/ .rubocop.yml])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Uncomment to register a new dependency of your gem
  # spec.add_dependency "example-gem", "~> 1.0"

  # For more information and examples about making a new gem, check out our
  # guide at: https://guides.rubygems.org/make-your-own-gem/
  
  spec.add_dependency "rack", ">= 2.2", "< 4.0"
  spec.add_dependency "redis", ">= 4.8", "< 6.0"
end
