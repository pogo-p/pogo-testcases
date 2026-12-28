// want: exits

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
	c := make(chan int)
	ps := map[string]*chan int{"a": &c}
	*ps["a"] = make(chan int)
	close(c)
	<-ctx.Done()
	<-c
}
