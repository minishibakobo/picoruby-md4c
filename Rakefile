require "tmpdir"

PICORUBY_REPO ="https://github.com/picoruby/picoruby.git"
PICORUBY_COMMIT = "d7a38804461d833a97c68fca12c6051a0dcf4e5a"
PICORUBY_DIR = File.join(__dir__, "vendor", "picoruby")
TEST_CONFIG = File.join(__dir__, "build_config", "test.rb")
TEST_VM = File.join(PICORUBY_DIR, "build", "md4c-test", "bin", "picoruby")

desc "fetch PicoRuby at the pinned commit into vendor/picoruby"
task :picoruby do
  next if `git -C #{PICORUBY_DIR} rev-parse HEAD 2>/dev/null`.strip == PICORUBY_COMMIT

  rm_rf PICORUBY_DIR
  source = ENV["PICORUBY_SOURCE"].to_s
  unless source.empty?
    raise "PICORUBY_SOURCE is not at #{PICORUBY_COMMIT}" unless `git -C #{source} rev-parse HEAD`.strip == PICORUBY_COMMIT

    mkdir_p PICORUBY_DIR
    (Dir.children(source) - ["build"]).each do |name|
      sh "cp", (RUBY_PLATFORM.include?("darwin") ? "-cR" : "-R"), File.join(source, name), PICORUBY_DIR
    end
    next
  end

  sh "git", "clone", "--quiet", "--no-checkout", "--depth", "1", PICORUBY_REPO, PICORUBY_DIR
  sh "git", "-C", PICORUBY_DIR, "fetch", "--quiet", "--depth", "1", "origin", PICORUBY_COMMIT
  sh "git", "-C", PICORUBY_DIR, "checkout", "--quiet", PICORUBY_COMMIT
  sh "git", "-C", PICORUBY_DIR, "submodule", "update", "--init", "--depth", "1", "--recursive"
end

desc "build the PicoRuby VM with this gem"
task build: :picoruby do
  sh({ "MRUBY_CONFIG" => TEST_CONFIG }, "rake", chdir: PICORUBY_DIR)
end

desc "build md4c's md2html from the pinned md4c (the reference test/spec_test.rb compares with)"
task md2html: :build do
  md4c = File.join(__dir__, "lib", "md4c")
  sources = %w[md2html/md2html.c md2html/cmdline.c src/md4c.c src/md4c-html.c src/entity.c].map { |f| File.join(md4c, f) }
  sh "cc", "-O2", "-DMD_VERSION_MAJOR=0", "-DMD_VERSION_MINOR=0", "-DMD_VERSION_RELEASE=0",
     "-I#{File.join(md4c, 'src')}", "-o", File.join(__dir__, "vendor", "md2html"), *sources
end

desc "run the picotest suite on the PicoRuby VM"
task test: :md2html do
  require File.join(PICORUBY_DIR, "mrbgems", "picoruby-picotest", "mrblib", "picotest.rb")
  ENV["RUBY"] = TEST_VM
  ENV["PICORUBY_MD4C_ROOT"] = __dir__
  tmpdir = Dir.mktmpdir
  failures = Picotest::Runner.new(File.join(__dir__, "test"), tmpdir: tmpdir).run
  rm_rf tmpdir
  exit 1 unless failures.zero?
end

task default: :test
