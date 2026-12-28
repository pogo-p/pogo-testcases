// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type S struct{ x int }
	type T struct{ s *S }
	k := &T{}
	c := make(chan int)
	<-ctx.Done()
	if len(os.Args) > 5 {
		k.s = &S{}
	}
	if k.s != nil {
		return
	}
	<-c
}
