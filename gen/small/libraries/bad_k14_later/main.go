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
	go func() { <-ctx.Done(); log.Print("x"); close(c) }()
	log.SetOutput(stuck{})
	<-c
}

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
