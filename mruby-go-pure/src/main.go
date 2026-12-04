package main

import (
	"errors"
	"fmt"
	"os"

	"github.com/dewasm/go-mruby-pure"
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

	vm, err := mruby.New()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	// WithFilename names the source so a backtrace points at the script
	// rather than at "-e".
	if _, err := vm.Eval(string(src), mruby.WithFilename(os.Args[1])); err != nil {
		var rerr *mruby.RubyError
		if errors.As(err, &rerr) {
			fmt.Fprintf(os.Stderr, "%s: %s (%s)\n", os.Args[1], rerr.Message, rerr.Class)
			for _, line := range rerr.Backtrace {
				fmt.Fprintf(os.Stderr, "\tfrom %s\n", line)
			}
		} else {
			fmt.Fprintln(os.Stderr, err)
		}
		os.Exit(1)
	}
}
