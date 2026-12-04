# Transpile every .gob fixture and print a digest per file, so the same run
# under CRuby can be diffed against this one. The fixtures are gob's own, from
# its test/cases.
#
# This deliberately stops at Printer.print: gob's own test then runs the Go
# formatter and compares ASTs with gipper, neither of which exists here. What
# is being checked is that mruby transpiles identically to CRuby.
cases = Dir["test/cases/**/*.gob"].sort
ok = 0
cases.each do |path|
  src = File.read(path)
  short = path.sub("test/cases/", "")
  begin
    go = Gob.transpile_to_go(src, path: path)
    ok += 1
    puts "#{short}\t#{go.bytesize}\t#{go.lines.size}\t#{go.gsub(/\s+/, ' ').strip.hash.abs % 100000000}"
  rescue Exception => e
    puts "#{short}\tFAIL\t#{e.class}\t#{e.message.to_s.lines.first.to_s.strip[0, 60]}"
  end
end
$stderr.puts "transpiled #{ok}/#{cases.size}"
