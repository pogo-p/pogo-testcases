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
	_ = ctx
	da, db := make(chan int), make(chan int)
	go func() { defer close(da); c := make(chan int); go func() { defer close(c); <-db }(); <-ctx.Done(); <-c }()
	go func() { defer close(db); <-ctx.Done(); <-da }()
	<-da
}
