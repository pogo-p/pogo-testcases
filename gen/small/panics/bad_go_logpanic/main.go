// want: crashes

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	defer func() { _ = recover() }()
	go log.Panic("x")
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
}
