# Xcode derives stringsdata and object names from the filename within each target.
require "yaml"

YAML.load_file("project.yml").fetch("targets").each do |target, spec|
  files = spec.fetch("sources", []).flat_map do |entry|
    path = entry.is_a?(Hash) ? entry.fetch("path") : entry
    File.directory?(path) ? Dir.glob(File.join(path, "**", "*.swift")) : [path]
  end
  files.grep(/\.swift$/i).group_by { |file| File.basename(file).downcase }.each_value do |paths|
    abort "#{target} has conflicting Swift filenames\n#{paths.join("\n")}" if paths.size > 1
  end
end
