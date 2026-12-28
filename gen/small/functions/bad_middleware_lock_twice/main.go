// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type h func()
	var mu sync.Mutex
	lock := func(n h) h { return func() { mu.Lock(); defer mu.Unlock(); n() } }
	f := lock(lock(func() {}))
	<-ctx.Done()
	f()
}
