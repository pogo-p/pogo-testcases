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
	da, db, q := make(chan int), make(chan int), make(chan int)
	go func() { defer close(da); <-db }()
	go func() { defer close(db); <-q }()
	<-ctx.Done()
	<-da
	close(q)
	<-db
}
