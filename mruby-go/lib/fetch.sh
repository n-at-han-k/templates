#!/usr/bin/env sh
# Fetch the three upstream sources this runs. They are not compiled into
# mruby; assemble.rb concatenates them into one script the interpreter runs.
#
# prism is pinned to 2.1.0 because the serialized AST format is version
# locked: the mruby-prism gem's Prism.dump writes 2.1.0, and the Ruby loader
# refuses anything else.
set -e
cd "$(dirname "$0")"
mkdir -p deps

[ -d deps/prism ] || git clone -q --depth 1 -b v2.1.0 https://github.com/ruby/prism deps/prism
[ -d deps/syntax_tree ] || git clone -q --depth 1 https://github.com/ruby-syntax-tree/syntax_tree deps/syntax_tree
[ -d deps/prettier_print ] || git clone -q --depth 1 https://github.com/ruby-syntax-tree/prettier_print deps/prettier_print

# Prism's Ruby API is half generated from templates/, and a clone has only the
# templates. Generate it with the host ruby.
if [ ! -f deps/prism/lib/prism/node.rb ]; then
  (cd deps/prism && ruby templates/template.rb)
fi
echo "deps ready"
