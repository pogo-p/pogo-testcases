// want: exits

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
	m["a"] <- 1
	<-m["a"]
	<-ctx.Done()
}
