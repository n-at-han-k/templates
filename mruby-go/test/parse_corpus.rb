# Parse a real Ruby file with Prism, inside mruby, and report what came back.
# test/learnruby.rb is https://learnxinyminutes.com/files/learnruby.rb --
# 642 lines covering most of the language, which makes it a good corpus.
path = ARGV[0] || "test/learnruby.rb"
src = File.read(path)

result = Prism.parse(src)

puts "file        #{path}"
puts "bytes       #{src.bytesize}"
puts "lines       #{src.lines.size}"
puts "success?    #{result.success?}"

unless result.success?
  puts "errors (#{result.errors.size}):"
  result.errors.first(10).each { |e| puts "  #{e}" }
  exit 1
end

counts = {}
total = 0
result.value.each do |node|
  total += 1
  counts[node.type] = (counts[node.type] || 0) + 1
end

puts "nodes       #{total}"
puts "distinct    #{counts.size} node types"
puts
puts "top 12 node types:"
counts.to_a.sort_by { |_, n| -n }.first(12).each do |type, n|
  puts "  #{n.to_s.rjust(5)}  #{type}"
end
