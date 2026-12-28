// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	var once sync.Once
	for range 2 {
		once.Do(func() { close(c) })
	}
	<-c
	<-ctx.Done()
}
