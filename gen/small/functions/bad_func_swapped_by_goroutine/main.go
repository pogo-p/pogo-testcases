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
	f := func() {}
	go func() { mu.Lock(); f = func() { select {} }; mu.Unlock() }()
	<-ctx.Done()
	mu.Lock()
	g := f
	mu.Unlock()
	g()
}
