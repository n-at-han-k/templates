package main

/*
#include <stdlib.h>
#include <mruby.h>
#include <mruby/compile.h>
#include <mruby/array.h>
#include <mruby/string.h>
#include <mruby/variable.h>

// Define ARGV and $0 the way the mruby command does. mrb_load_nstring on its
// own defines neither, so a script reading ARGV raises NameError here while
// working under `mruby`.
static void set_argv(mrb_state *mrb, const char *script, char **argv, int argc) {
  mrb_value ary = mrb_ary_new_capa(mrb, argc);
  for (int i = 0; i < argc; i++) {
    mrb_ary_push(mrb, ary, mrb_str_new_cstr(mrb, argv[i]));
  }
  mrb_define_global_const(mrb, "ARGV", ary);
  mrb_gv_set(mrb, mrb_intern_lit(mrb, "$0"), mrb_str_new_cstr(mrb, script));
}
*/
import "C"

import (
	"fmt"
	"os"
	"unsafe"
)

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintf(os.Stderr, "usage: %s script.rb [args...]\n", os.Args[0])
		os.Exit(2)
	}
	script := os.Args[1]

	src, err := os.ReadFile(script)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	mrb := C.mrb_open()
	if mrb == nil {
		fmt.Fprintln(os.Stderr, "mrb_open failed")
		os.Exit(1)
	}
	defer C.mrb_close(mrb)

	cscript := C.CString(script)
	defer C.free(unsafe.Pointer(cscript))

	// Everything after the script name is the script's own ARGV. The slice
	// carries one spare element so &cargv[0] is valid when there are no args.
	rest := os.Args[2:]
	cargv := make([]*C.char, len(rest)+1)
	for i, a := range rest {
		cargv[i] = C.CString(a)
		defer C.free(unsafe.Pointer(cargv[i]))
	}
	C.set_argv(mrb, cscript, (**C.char)(unsafe.Pointer(&cargv[0])), C.int(len(rest)))

	// Name the source so a backtrace points at the script rather than "-e".
	cxt := C.mrb_ccontext_new(mrb)
	defer C.mrb_ccontext_free(mrb, cxt)
	C.mrb_ccontext_filename(mrb, cxt, cscript)

	csrc := C.CString(string(src))
	defer C.free(unsafe.Pointer(csrc))

	C.mrb_load_nstring_cxt(mrb, csrc, C.size_t(len(src)), cxt)
	if mrb.exc != nil {
		C.mrb_print_error(mrb)
		os.Exit(1)
	}
}
