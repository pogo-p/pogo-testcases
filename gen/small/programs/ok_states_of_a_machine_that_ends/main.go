// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	type st func() st
	var a, b, end st
	n := 0
	a = func() st {
		select {
		case <-ctx.Done():
			return end
		case <-time.After(1):
			return b
		}
	}
	b = func() st { n++; time.Sleep(1); return a }
	end = func() st { return nil }
	for s := a; s != nil; {
		s = s()
	}
}
