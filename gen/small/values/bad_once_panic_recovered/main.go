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
	var once sync.Once
	f := func() { defer func() { recover(); <-ctx.Done(); select {} }(); once.Do(func() { panic("x") }) }
	f()
}
