// want: hangs

package main

import (
	"context"
	"os"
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
	k := &q{done: len(os.Args) > 5}
	is := func() bool { k.mu.Lock(); d := k.done; k.mu.Unlock(); return d }
	<-ctx.Done()
	for !is() {
		time.Sleep(time.Millisecond)
	}
}
