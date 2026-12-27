task default: %w[lint test]

desc "Run test/ on PicoRuby with this gem"
task :test do
  sh RbConfig.ruby, "test/run.rb"
end

desc "Check the code that CRuby runs with RuboCop's Lint"
task :lint do
  sh "bundle", "exec", "rubocop", "Gemfile", "Rakefile", "mrbgem.rake", "test/build_config.rb", "test/run.rb", "test/support"
end
