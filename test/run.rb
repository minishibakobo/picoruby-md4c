# Runs test/ on PicoRuby with this gem
require_relative "support/vm_build"

ROOT = File.realpath("..", __dir__)
BUILD = File.join(ROOT, "build")
MD4C = File.join(ROOT, "lib", "md4c")
PICORUBY = ["https://github.com/picoruby/picoruby.git", "09dbb9d040f47916896aae265a44b62241381e14", %w[
  mrbgems/mruby-bin-mrbc mrbgems/mruby-compiler mrbgems/picoruby-machine/lib/estalloc
  mrbgems/picoruby-mruby/lib/mruby mrbgems/picoruby-mrubyc/lib/mrubyc
]].freeze # 4.1.0
PICOTEST_PARALLEL = ["https://github.com/minishibakobo/picoruby-picotest-parallel.git", "78906f9824e2af95832fbb9ae1cc70794f3f5f78"].freeze

# The renderer test/spec_test.rb compares with, from the md4c that the build of the gem fetched
def build_md2html
  sources = %w[md2html/md2html.c md2html/cmdline.c src/md4c.c src/md4c-html.c src/entity.c].map { |name| File.join(MD4C, name) }
  exe = File.join(BUILD, "md2html")
  command = [ENV["CC"] || "cc", "-O2", "-DMD_VERSION_MAJOR=0", "-DMD_VERSION_MINOR=0", "-DMD_VERSION_RELEASE=0",
             "-I#{File.join(MD4C, "src")}", "-o", exe, *sources]
  id = Digest::SHA256.hexdigest([command.join(" "), *Dir[File.join(MD4C, "{md2html,src}", "*")].sort.map { |path| File.binread(path) }].join("\0"))
  stamp = "#{exe}.stamp"
  return if File.exist?(exe) && File.exist?(stamp) && File.read(stamp) == id

  Checkout.run(*command)
  File.write(stamp, id)
end

source = Checkout.fetch(BUILD, *PICORUBY)
libraries = [File.join(source, "mrbgems/picoruby-picotest/mrblib"), File.join(Checkout.fetch(BUILD, *PICOTEST_PARALLEL), "mrblib")]
vm = VMBuild.new(source: source, target: "md4c-test", config: File.join(__dir__, "build_config.rb"), gems: { "picoruby-md4c" => ROOT })
puts vm.build(vm.bin("picoruby"), File.join(MD4C, "test", "spec.txt")) ? "built #{vm.bin("picoruby")}" : "the build is up to date"
build_md2html
Dir.chdir(ROOT)
output, passed = vm.picotest("picoruby", File.join(ROOT, "test"), libraries)
puts output
exit passed
