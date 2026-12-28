// want: hangs

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	go func() {
		defer func() { _ = recover() }()
		defer close(c)
		defer func() { select {} }()
		defer log.Panic("x")
		<-ctx.Done()
	}()
	<-c
}
