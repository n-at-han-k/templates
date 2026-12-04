module Prism
  class Node
    include Enumerable

    # Depth-first over self and every descendant.
    def each(&block)
      return to_enum(:each) unless block
      yield self
      child_nodes.each { |child| child.each(&block) }
      self
    end

    def end_offset = start_offset + length

    def to_s = slice
  end

  class Result
    def failure? = !success?

    # Raises unless the parse was clean, the way a parser front end wants it.
    def value!
      raise SyntaxError, errors.join("\n") unless success?
      value
    end
  end
end

module Prism
  class << self
    # Prism's Ruby deserializer asserts the buffer is BINARY
    # (`raise unless serialized.encoding == Encoding::BINARY` in
    # Serialize::Loader#initialize). mruby hands back a UTF-8 string from
    # mrb_str_new, so relabel it here rather than in C, where mruby's encoding
    # support is thinner.
    alias_method :_dump_raw, :dump

    def dump(source)
      _dump_raw(source).force_encoding(Encoding::BINARY)
    end
  end
end
