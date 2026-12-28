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
	var mu sync.Mutex
	lock := func() func() { mu.Lock(); return mu.Unlock }
	<-ctx.Done()
	u := lock()
	u2 := lock()
	u2()
	u()
}
