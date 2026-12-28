// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	all := func(ts ...func()) {
		c := make(chan int)
		for _, f := range ts {
			go func() { f(); c <- 1 }()
		}
		for range len(ts) + 1 {
			<-c
		}
	}
	all(func() {}, func() {}, func() {})
	<-ctx.Done()
}
