// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type q struct {
		mu   sync.Mutex
		done bool
	}
	k := &q{}
	is := func() bool { k.mu.Lock(); defer k.mu.Unlock(); return k.done }
	<-ctx.Done()
	for !is() {
		time.Sleep(time.Millisecond)
	}
}
