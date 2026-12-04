# Shims for the handful of CRuby things Prism's and syntax_tree's Ruby need
# that mruby does not have. Loaded before either of them.

# Prism's serializer reads the AST out of a byte buffer. It carries its own
# pure-Ruby FastStringIO for TruffleRuby and otherwise reaches for ::StringIO,
# and mruby has neither. Only these four methods are used, and mruby's String
# has getbyte/byteslice/bytesize to build them on.
unless defined?(StringIO)
  class StringIO
    attr_accessor :pos

    def initialize(string)
      @string = string
      @pos = 0
    end

    def getbyte
      byte = @string.getbyte(@pos)
      @pos += 1
      byte
    end

    def read(n = nil)
      if n.nil?
        slice = @string.byteslice(@pos, @string.bytesize - @pos)
        @pos = @string.bytesize
      else
        slice = @string.byteslice(@pos, n)
        @pos += n
      end
      slice
    end

    def eof?
      @pos >= @string.bytesize
    end
  end
end

# Prism's deserializer resolves the encoding named in the serialized stream
# with Encoding.find. mruby-encoding ships the constants but not the lookup,
# and it only really distinguishes UTF-8 from binary, so map onto what it has
# and treat anything else as UTF-8 rather than raising.
unless Encoding.respond_to?(:find)
  def Encoding.find(name)
    case name.to_s.upcase.tr("_", "-")
    when "BINARY", "ASCII-8BIT" then Encoding::BINARY
    when "US-ASCII", "ASCII"    then Encoding::US_ASCII
    else                             Encoding::UTF_8
    end
  end
end
