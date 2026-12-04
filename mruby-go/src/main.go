package main

/*
#include <stdlib.h>
#include <mruby.h>
#include <mruby/compile.h>
*/
import "C"

import (
	"fmt"
	"os"
	"unsafe"
)

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintf(os.Stderr, "usage: %s script.rb\n", os.Args[0])
		os.Exit(2)
	}

	src, err := os.ReadFile(os.Args[1])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	mrb := C.mrb_open()
	defer C.mrb_close(mrb)

	csrc := C.CString(string(src))
	defer C.free(unsafe.Pointer(csrc))

	C.mrb_load_nstring(mrb, csrc, C.size_t(len(src)))
	if mrb.exc != nil {
		C.mrb_print_error(mrb)
		os.Exit(1)
	}
}
