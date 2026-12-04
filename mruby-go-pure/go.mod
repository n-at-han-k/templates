module mruby-go-pure

go 1.27.4

require github.com/dewasm/go-mruby-pure v0.0.0-20260825011323-666358b31aaa

// The interpreter is rebuilt from mruby master (Prism) with the mruby-prism
// gem compiled in -- see the mrubyvm derivation in flake.nix -- so the module
// resolves to the local copy whose mrubyvm/ holds that generated code.
replace github.com/dewasm/go-mruby-pure => ./deps/go-mruby-pure
