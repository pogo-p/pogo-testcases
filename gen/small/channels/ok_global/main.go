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
	go work()
	<-ctx.Done()
	close(quit)
	<-done
}

var quit, done = make(chan int), make(chan int)

func work() { <-quit; close(done) }
