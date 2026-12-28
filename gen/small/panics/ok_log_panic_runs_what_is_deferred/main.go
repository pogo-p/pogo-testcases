// want: exits

package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	go func() { defer func() { _ = recover(); close(c) }(); <-ctx.Done(); log.Panicf("x") }()
	<-c
}
