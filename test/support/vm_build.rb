require "digest"
require "etc"
require "fileutils"

# A repository at a commit, fetched once
module Checkout
  def self.fetch(root, repository, commit, submodules = [])
    dir = File.join(root, "#{File.basename(repository, ".git")}-#{Digest::SHA256.hexdigest([commit, *submodules].join(" "))[0, 12]}")
    done = File.join(dir, ".git", "fetched")
    return dir if File.exist?(done)

    FileUtils.rm_rf(dir)
    run "git", "init", "--quiet", dir
    run "git", "-C", dir, "fetch", "--quiet", "--depth", "1", repository, commit
    run "git", "-C", dir, "checkout", "--quiet", "FETCH_HEAD"
    run "git", "-C", dir, "submodule", "--quiet", "update", "--init", "--depth", "1", "--jobs", "8", *submodules unless submodules.empty?
    FileUtils.touch(done)
    dir
  end

  def self.run(*command)
    system(*command) || raise("failed: #{command.join(" ")}")
  end
end

# A PicoRuby built for the tests. It is built again when the content of what it is made from differs,
# whatever the times of the files say.
class VMBuild
  # What mruby's build and the compiler read
  VARIABLES = %w[
    CC CXX LD AR YACC CFLAGS CXXFLAGS LDFLAGS CPATH C_INCLUDE_PATH LIBRARY_PATH SDKROOT MACOSX_DEPLOYMENT_TARGET PICORB_DEBUG
  ].freeze

  # source: a checkout of PicoRuby that nothing else writes to
  # target: the name of the MRuby::Build in config, a build config
  # gems: this repository's gems that config adds, by name, with their directories
  def initialize(source:, target:, config:, gems:)
    @source = source
    @root = File.dirname(source)
    @target = target
    @config = config
    @gems = gems
    @env = openssl
  end

  # A tree of its own for each VM: PicoRuby's build writes into the source tree, so that two cannot share one
  def dir = File.join(@root, @target)
  def output = File.join(dir, "build", @target)
  def bin(name) = File.join(output, "bin", name)
  def log = File.join(@root, "#{@target}.log")

  # products: the files that the build has to leave. Returns whether it built
  def build(*products)
    base = digest(File.basename(@source), File.read(@config), File.read(__FILE__), RUBY_DESCRIPTION, compiler,
                  *VARIABLES.map { |name| "#{name}=#{ENV[name]}" }, *@env.to_a.flatten,
                  *gem_files.select { |path| File.basename(path) == "mrbgem.rake" }.map { |path| File.read(path) })
    id = "#{base} #{digest(*gem_files.flat_map { |path| [path, File.binread(path)] })}"
    before = File.exist?(stamp) ? File.read(stamp) : ""
    return false if before == id && products.all? { |path| File.exist?(path) }

    FileUtils.rm_f(stamp)
    copy_source unless before.start_with?(base)
    # Without what was made from the gems, their time does not decide what is compiled
    FileUtils.rm_rf(@gems.keys.map { |name| File.join(output, "mrbgems", name) })
    ok = system(@env.merge("MRUBY_CONFIG" => @config), "rake", "all", chdir: dir, out: log, err: [:child, :out])
    # After a failure too, only what the gems made has to go before the next build
    File.write(stamp, ok ? id : "#{base} failed")
    missing = products.reject { |path| File.exist?(path) }
    raise "#{File.read(log)}\n#{@target}: the build failed" unless ok && missing.empty?

    true
  end

  # Runs the tests of a directory. libraries: the mrblib of picotest and picotest-parallel.
  # In a process of its own: picotest loads the test classes into the process that runs it. Returns the output and whether all passed
  PICOTEST = 'exit Picotest::Runner.new(ARGV[0], require_name: (ARGV[2] unless ARGV[2].empty?), tmpdir: ARGV[1]).run_parallel(jobs: ARGV[3].to_i)'.freeze
  def picotest(program, tests, libraries, require_name: nil)
    tmpdir = File.join(@root, "tmp", @target)
    FileUtils.rm_rf(tmpdir)
    FileUtils.mkdir_p(tmpdir)
    output = IO.popen([{ "RUBY" => bin(program), "TMPDIR" => tmpdir }, RbConfig.ruby, *libraries.flat_map { |dir| ["-I", dir] },
                       "-r", "picotest", "-r", "picotest-parallel", "-e", PICOTEST,
                       tests, tmpdir, require_name.to_s, Etc.nprocessors.to_s], err: [:child, :out], &:read)
    [output, $?.success?]
  end

  private

  def stamp = File.join(@root, "#{@target}.stamp")
  def digest(*texts) = Digest::SHA256.hexdigest(texts.map { |text| "#{text.bytesize}:#{text}" }.join)
  def compiler = IO.popen([*(ENV["CC"] || "gcc").split, "--version"], err: [:child, :out], &:read)

  def gem_files
    @gems.values.flat_map { |gem| Dir[File.join(gem, "{mrbgem.rake,{include,mrblib,ports,src,tools}/**/*}")] }
         .select { |path| File.file?(path) }.uniq.sort
  end

  def copy_source
    FileUtils.rm_rf(dir)
    Checkout.run "cp", (RUBY_PLATFORM.include?("darwin") ? "-cR" : "-R"), @source, dir
  end

  # Homebrew keeps OpenSSL out of the compiler's search path
  def openssl
    return {} unless RUBY_PLATFORM.include?("darwin") && VARIABLES.grep(/FLAGS|PATH/).none? { |name| ENV[name] }

    prefix = Dir["{/opt/homebrew,/usr/local}/opt/openssl@*"].max
    prefix ? { "CPATH" => "#{prefix}/include", "LIBRARY_PATH" => "#{prefix}/lib" } : {}
  end
end
