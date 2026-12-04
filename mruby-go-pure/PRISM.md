# Prism in these two templates

## What Prism is here

[Prism](https://github.com/ruby/prism) is CRuby's parser, and since **mruby
4.1** it is *the* mruby compiler. The lrama-based compiler was deleted in that
release along with the `parse.y` grammar, the `lrama` and `full-core-lrama`
gemboxes and `build_config/lrama.rb`. mruby carries Prism as a git submodule at
`mrbgems/mruby-compiler/lib/prism`.

Two consequences shape everything below.

**There is no Ruby-level Prism API.** Prism is the C parser behind
`mrb_load_nstring`; it does not expose an AST to Ruby. Measured on the
interpreter this repo builds:

```console
$ mruby -e 'puts MRUBY_VERSION; puts defined?(Prism).inspect'
4.1.0
nil
```

So "use Prism" from a `.rb` file cannot mean `Prism.parse(src)`. It means
*being compiled by Prism*, which is observable only through syntax that the old
grammar did not accept. `hello.rb` in both templates is written to be exactly
that probe.

**Prism arrives with the mruby version, not as a gem.** There is no
`mruby-prism` in mruby's tree and none in the
[mgem-list](https://github.com/mruby/mgem-list); you get Prism by building
mruby >= 4.1.

### On `mruby-parser`

`doc/guides/mrbgems.md` mentions a gem named `mruby-parser`:

```ruby
# Add GEM dependency mruby-parser.
# The version must be between 1.0.0 and 1.5.2 .
spec.add_dependency('mruby-parser', '>= 1.0.0', '<= 1.5.2')
```

That is a **placeholder in a documentation example**, not a gem you can add.
The snippet exists to show `add_dependency`'s version-requirement syntax. Three
checks against the tree this repo builds:

- `mruby-parser` appears nowhere in mruby outside that one doc file
- it is not in the [mgem-list](https://github.com/mruby/mgem-list)
- the real `examples/mrbgems/c_and_ruby_extension_example/mrbgem.rake` the
  snippet is modelled on declares no dependencies at all

No GitHub repository by that name exists either; a search returns only
unrelated gems (`mruby-uri-parser`, `mruby-html-parser`, `mruby-body-parser`).
The neighbouring names in the same snippet (`mruby-uv`, `mruby-onig-regexp`,
`mruby-process`) *are* real mgems, which is what makes the example misleading.

Nor is there a gem route to Prism: no `mruby-parser`, and no `mruby-prism`.
Parsing in mruby is `mruby-compiler`, in-tree, and from 4.1 that gem *is*
Prism.

## Where the two templates stand

| | `mruby-go` | `mruby-go-pure` |
| --- | --- | --- |
| binding | cgo against `libmruby.a` | pure Go, no cgo |
| mruby | master `6973b22` = **4.1.0** | **4.0.0** (pinned in the upstream `Makefile`) |
| compiler | **Prism** | lrama / `parse.y` |

`mruby-go` is already on Prism — 349 `pm_*` symbols are linked into the
`libmruby.a` its flake builds, because `fetchSubmodules = true` brings the
Prism submodule in.

`mruby-go-pure` is not, and that is the gap this file is about.

## The measured difference

Running the shared `hello.rb`:

```console
$ cd ../mruby-go && nix develop -c go run ./src hello.rb     # Prism
Hello from Prism!
a parser
the number 42
[1, 4, 9]

$ nix develop -c go run ./src hello.rb                       # parse.y
hello.rb: line 15: syntax error, unexpected string literal (SyntaxError)
```

Construct by construct:

| construct | 4.1 (Prism) | 4.0 (`parse.y`) |
| --- | --- | --- |
| `"#$global"`, `"#@ivar"` brace-less interpolation | interpolates | **emits the text literally, no error** |
| `in "str"` — a String as a pattern | matches | `SyntaxError` |
| `it` implicit block parameter | works | `NoMethodError` |
| `_1` numbered parameter | works | works |
| `in [*, 2, *]` find pattern | works | works |

The first row is the one to worry about: it is a silent wrong answer, not a
failure.

## Adding Prism to go-mruby-pure

Prism is not something this project links in; it comes with mruby 4.1, so the
task is **bumping the mruby that upstream compiles to wasm and regenerating
`mrubyvm/`**. Upstream's pipeline is `mruby -> (zig cc) wasm32-wasi ->
(dewasm) Go`, driven by its `Makefile`. Nothing here is a runtime dependency:
the regenerated `mrubyvm/` is committed Go source.

### 1. Change the version *and* the URL

```make
-MRUBY_VERSION := 4.0.0
-MRUBY_URL := https://github.com/mruby/mruby/archive/refs/tags/$(MRUBY_VERSION).tar.gz
-MRUBY_SHA256 := e2ea271dbed14e9f2b33df773ae447b747dbc242ce2675022c0a57efea85a7b4
+MRUBY_VERSION := 4.1.0
+MRUBY_URL := https://github.com/mruby/mruby/releases/download/$(MRUBY_VERSION)/mruby-$(MRUBY_VERSION).tar.gz
+MRUBY_SHA256 := d3f2e4e28b1442f0cafdfa1adf9abdc088611faa7d5833fab66c306fc0b8de15
```

The URL change is not cosmetic and is the easiest thing to get wrong. mruby's
README says the GitHub-generated tag archives omit the Prism submodule and
therefore do not build. Counted:

| tarball | files matching `prism` |
| --- | --- |
| `releases/download/4.1.0/mruby-4.1.0.tar.gz` | 2767 |
| `archive/refs/tags/4.1.0.tar.gz` (current scheme) | 2 |

The release asset carries `lib/prism/templates/template.rb`, so the build
generates Prism's sources with host Ruby and never needs `git submodule
update`. The sha256 above is from mruby's own published
`mruby-4.1.0.sha256` and was verified against the downloaded file.

### 2. Rebase the two vm patches — this is the real work

`wasm/vm-split.patch` and `wasm/vm-pc-local.patch` rewrite `src/vm.c`, which
moved a lot between 4.0 and 4.1. Dry-run against 4.1.0:

```
vm-split.patch     : hunk 1 FAILED, hunk 2 ok (+1394 lines), hunk 3 FAILED  -> 2 of 3 failed
vm-pc-local.patch  : hunks 3 and 4 FAILED, the other 7 ok (offsets +718..+1248)
```

These have to be reapplied by hand against 4.1's `src/vm.c`. They are not
incidental: `vm-split` exists because dewasm has to translate the VM's giant
dispatch function, and `vm-pc-local` keeps the program counter in a local.

### 3. `wasm/build_config.rb` needs no gem changes

It selects gems individually with `conf.gem core: name` rather than naming a
gembox, so the 4.1 gembox renames do not reach it, and all 17 gems it lists
still exist in 4.1.0 — including `mruby-compiler`, which in 4.1 *is* the Prism
compiler. Bumping the version is enough to pull Prism in.

### 4. Consider `PRISM_DEPTH_MAXIMUM` for the wasm stack

`mruby-compiler/mrbgem.rake` defaults Prism's nesting cap to 256 because Prism
is recursive-descent and mruby has no stack-overflow backstop, noting that
"targets on a tiny stack can lower it". The wasm build links with
`-z stack-size=1048576` (1 MiB), so deeply nested source is worth testing, and
the define can be lowered in `build_config.rb` if it faults.

Expect the generated interpreter to grow: Prism is a larger parser than
`parse.y`, and `mrubyvm/mruby_gen.go` is already 13 MB.

### 5. Run the regeneration

A `regen` devShell in this flake carries the toolchain:

```console
$ nix develop .#regen
```

It provides zig (the wasm32-wasi cross compiler), host ruby + rake, cargo,
binaryen, and the `shasum`/`patch`/`curl` the Makefile calls. **dewasm is not
packaged in nixpkgs**, so build it from source once and point the Makefile at
it:

```console
$ git clone https://github.com/dewasm/dewasm && cd dewasm
$ git checkout "$(cat ../go-mruby-pure/DEWASM_REVISION)"   # c89662a
$ cargo build --release
$ cd ../go-mruby-pure && make DEWASM_BIN=$PWD/../dewasm/target/release/dewasm
```

Pin the revision in `DEWASM_REVISION`; the generated code is only reproducible
against the translator it was produced with.

### 6. Verify with `hello.rb`

The regeneration worked when this template's `hello.rb` prints the same four
lines `mruby-go` prints, instead of a `SyntaxError` on line 15.

## syntax_tree

If the goal is the `syntax_tree` gem, **none of the Prism work above is
needed.** Two premises do not hold:

**syntax_tree does not use Prism.** Its RubyGems summary is literally "A
parser based on ripper", and its README describes it as "built on top of the
internal CRuby parser" with "only standard library dependencies" — its one
runtime dependency is `prettier_print`. Prism is a *separate* gem. Both are
Kevin Newton's work, which is probably where the association comes from, but
syntax_tree never calls into Prism.

**syntax_tree cannot run inside mruby, with or without Prism.** It needs
`Ripper`, and mruby has neither Ripper nor a gem loader:

```console
$ mruby -e 'puts defined?(Ripper).inspect; puts defined?(require).inspect'
nil
nil
```

mrbgems are compiled into the interpreter at build time from C and a Ruby
subset; there is no path that loads a CRuby gem at runtime.

### How to actually use it

syntax_tree is a **host-side tool that operates on `.rb` files**, which is
orthogonal to which parser mruby embeds. Both templates' default devShell now
carries it, so it already works:

```console
$ nix develop
Loaded Go go1.27.4 (cgo disabled, pure-Go mruby) + stree 6.3.0

$ stree ast hello.rb      # AST
$ stree format hello.rb   # formatted source on stdout
$ stree check hello.rb    # exit 1 if not formatted
$ stree write hello.rb    # format in place
```

It is not in nixpkgs, so `nix/gems/` holds a `Gemfile`, a `Gemfile.lock` and
the `gemset.nix` bundix generated from it, and `bundlerEnv` builds the pair.
Both gems are pure Ruby, so there is nothing to compile. To add another gem,
edit `nix/gems/Gemfile` and re-run `bundle lock && bundix` in that directory.

CRuby 3.4's Ripper parses everything in `hello.rb` — `it`, `in "str"` patterns
and brace-less interpolation all round-trip — so the newest syntax is not a
problem for the tool.

### The catch worth knowing

`stree format` **normalizes brace-less interpolation**:

```diff
-puts "#$greeting from #@target!"
+puts "#{$greeting} from #{@target}!"
```

That cuts both ways against the table above. Measured on the formatted file:

- it **removes** the silent-divergence hazard — `"#{$g}"` prints correctly on
  mruby 4.0, where `"#$g"` printed the text literally
- it **does not** help the `in "str"` pattern, which survives formatting
  untouched and still fails on 4.0 with `SyntaxError` at line 15

So running your Ruby through `stree write` makes it *more* portable backwards,
but it is not a substitute for the runtime accepting 4.1 syntax. That is still
what the Prism upgrade buys.

`hello.rb` is deliberately left unformatted (`stree check` reports it), because
formatting it would rewrite the brace-less interpolation the file exists to
demonstrate.

### If you wanted a Prism AST instead

The `prism` gem (v2.1.0) is the real Prism Ruby API and a drop-in alternative
to syntax_tree for parsing — `Prism.parse(source)`. It is also CRuby-only, so
it belongs in the same host-side slot as syntax_tree, not inside mruby. Adding
it is one line in `nix/gems/Gemfile`. Prism inside mruby stays what it is: the
C compiler, with no Ruby-visible AST.

## Which template to reach for

Needing Prism today is a reason to pick `mruby-go`: it is on 4.1 and current
with upstream. `mruby-go-pure` buys no cgo, static binaries and working cross
compilation (verified for `darwin/arm64` and `windows/amd64`) at the cost of
tracking an mruby that upstream has to re-translate.
