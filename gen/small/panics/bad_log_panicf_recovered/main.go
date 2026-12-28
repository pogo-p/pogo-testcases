// want: hangs

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	done := make(chan int)
	go func() { defer func() { _ = recover() }(); <-ctx.Done(); log.Panicf("%d", 1); close(done) }()
	<-done
}
