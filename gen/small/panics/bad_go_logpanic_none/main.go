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
	defer func() { _ = recover() }()
	c := make(chan int)
	go func() { defer func() { _ = recover() }(); log.Panic("x"); close(c) }()
	<-ctx.Done()
	<-c
}
