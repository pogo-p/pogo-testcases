// want: exits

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
	var a, b sync.Mutex
	lock := func(mu *sync.Mutex, n h) h { return func() { mu.Lock(); defer mu.Unlock(); n() } }
	f := lock(&a, lock(&b, func() {}))
	<-ctx.Done()
	f()
}
