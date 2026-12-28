// want: hangs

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
	f := func() {}
	for i := range 2 {
		f()
		if i == 0 {
			f = func() { select {} }
		}
	}
	<-ctx.Done()
}
