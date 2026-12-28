// want: hangs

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
	var a, b st
	a = func() st {
		select {
		case <-ctx.Done():
			return b
		case <-time.After(1):
			return b
		}
	}
	b = func() st { time.Sleep(1); return a }
	for s := a; s != nil; {
		s = s()
	}
}
