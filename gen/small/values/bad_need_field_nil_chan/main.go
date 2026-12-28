// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type s struct{ c chan int }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	x := &s{}
	go func() { x.c = make(chan int) }()
	<-ctx.Done()
	if x.c != nil {
		<-x.c
	}
}
