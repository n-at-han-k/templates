# Every node type and count, one per line, sorted -- a stable fingerprint of
# the tree that can be diffed against CRuby's prism gem.
src = File.read(ARGV[0] || "test/learnruby.rb")
r = Prism.parse(src)
abort r.errors.join("\n") unless r.success?
counts = {}
r.value.each { |n| counts[n.type] = (counts[n.type] || 0) + 1 }
counts.keys.map(&:to_s).sort.each { |k| puts "#{k} #{counts[k.to_sym]}" }
