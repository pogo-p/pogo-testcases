// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	start := func() func() { done := make(chan int); go func() { select {} }(); return func() { <-done } }
	end := start()
	defer end()
	<-ctx.Done()
}
