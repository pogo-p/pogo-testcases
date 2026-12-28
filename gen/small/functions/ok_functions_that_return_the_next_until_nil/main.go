// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	type st func() st
	b := st(func() st { return nil })
	a := st(func() st { <-ctx.Done(); return b })
	for s := a; s != nil; {
		s = s()
	}
}
