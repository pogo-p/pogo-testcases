// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

type s struct{ stop func() }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	x := &s{stop: func() { close(c) }}
	go func() { x.stop = func() {} }()
	<-ctx.Done()
	time.Sleep(time.Millisecond)
	x.stop()
	<-c
}
