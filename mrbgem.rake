MRuby::Gem::Specification.new('picoruby-md4c') do |spec|
  spec.license = 'MIT'
  spec.author  = 'bash0C7'
  spec.summary = 'md4c (CommonMark/GFM parser) binding for PicoRuby'

  md4c_repo = "https://github.com/mity/md4c.git"
  md4c_commit = "7fc1815a5eeba2af7d6120a76202bf59f3b6e6e4"
  md4c_dir = "#{dir}/lib/md4c"

  unless File.directory?("#{md4c_dir}/.git") &&
         `git -C #{md4c_dir} rev-parse HEAD 2>/dev/null`.strip == md4c_commit &&
         `git -C #{md4c_dir} status --porcelain 2>&1`.empty?
    FileUtils.rm_rf(md4c_dir)
    sh "git", "clone", "--quiet", "--no-checkout", "--depth", "1", md4c_repo, md4c_dir
    sh "git", "-C", md4c_dir, "fetch", "--quiet", "--depth", "1", "origin", md4c_commit
    sh "git", "-C", md4c_dir, "checkout", "--quiet", md4c_commit
  end

  spec.cc.include_paths << "#{md4c_dir}/src"
  spec.objs += %w[md4c.c entity.c md4c-html.c].map do |name|
    objfile("#{md4c_dir}/src/#{name}".relative_path_from(dir).pathmap("#{build_dir}/%X"))
  end
end
