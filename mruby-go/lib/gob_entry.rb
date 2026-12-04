# Gob.transpile / Gob.transpile_to_go, as gob's own lib/gob.rb defines them,
# minus the validation pass: `check:` there pulls in rubocop, which is a
# harness this does not carry.
module Gob
  def self.transpile(source, path: nil)
    Transpilation::Context.global_for(path) if path
    Transpilation::Runner.new.call(RubyParser.parse(source))
  end

  def self.transpile_to_go(source, path: nil)
    Go::Printer.print(transpile(source, path: path))
  end
end
