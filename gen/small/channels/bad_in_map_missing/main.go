// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	m := map[string]chan int{"a": make(chan int, 1)}
	<-ctx.Done()
	<-m["b"]
}
