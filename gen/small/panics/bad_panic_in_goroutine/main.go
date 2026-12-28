// want: crashes

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	go func() { defer close(ch); <-ctx.Done(); panic("x") }()
	<-ch
	time.Sleep(time.Second)
}
