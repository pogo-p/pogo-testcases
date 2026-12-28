// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type st func() st
	var idle, busy st
	idle = func() st {
		select {
		case <-ctx.Done():
			return nil
		case <-time.After(5 * time.Millisecond):
			return busy
		}
	}
	busy = func() st { time.Sleep(time.Millisecond); return idle }
	for s := idle; s != nil; {
		s = s()
	}
}
