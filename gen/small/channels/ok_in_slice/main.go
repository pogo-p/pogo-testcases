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
	cs := []chan int{make(chan int), make(chan int)}
	for _, c := range cs {
		go func() { <-c }()
	}
	<-ctx.Done()
	for _, c := range cs {
		close(c)
	}
}
