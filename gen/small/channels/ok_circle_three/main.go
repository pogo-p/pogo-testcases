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
	_ = ctx
	a, b, c := make(chan int), make(chan int), make(chan int)
	go func() { defer close(a); <-ctx.Done(); <-b }()
	go func() { defer close(b); <-ctx.Done(); <-c }()
	go func() { defer close(c); <-ctx.Done() }()
	<-a
	<-b
	<-c
}
