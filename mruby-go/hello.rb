# Parsed by Prism, mruby's compiler since 4.1. Each construct below is
# accepted by Prism and not by the lrama/parse.y grammar it replaced, so
# running this file is also a test for which compiler is underneath.

$greeting = "Hello"
@target   = "Prism"

# Brace-less interpolation of a global and an instance variable.
# Pre-Prism this is not an error: it prints the text as written.
puts "#$greeting from #@target!"

# A String used as a pattern. Pre-Prism this is a SyntaxError.
def classify(x)
  case x
  in "prism"      then "a parser"
  in Integer => n then "the number #{n}"
  else                 "something else"
  end
end

puts classify("prism")
puts classify(42)

# The implicit block parameter. Pre-Prism `it` is an undefined method.
puts [1, 2, 3].map { it * it }.inspect
