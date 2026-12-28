// want: crashes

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
	fs := []func(){func() {}, func() {}}
	ch := make(chan int)
	<-ctx.Done()
	close(ch)
	close(ch)
	for _, f := range fs {
		f()
	}
}
