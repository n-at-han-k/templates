# Prism's AST, from Ruby, inside mruby -- via the mruby-prism gem in
# mrbgems/mruby-prism. The parser is the one mruby already compiles with.
src = <<~'RUBY'
  class Greeter
    def greet(name) = "hello, #{name}"
  end
RUBY

result = Prism.parse(src)
abort result.errors.join("\n") unless result.success?

result.value.each do |node|
  next unless %i[class_node def_node string_node].include?(node.type)
  puts "#{node.type.to_s.ljust(12)} #{node.slice.lines.first.strip}"
end

puts "total nodes: #{result.value.count}"
