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
	defer func() { _ = recover() }()
	func() {
		defer func() { _ = recover() }()
		<-ctx.Done()
		defer close(c)
		defer func() { select {} }()
		log.Panicf("x")
	}()
	<-c
}
