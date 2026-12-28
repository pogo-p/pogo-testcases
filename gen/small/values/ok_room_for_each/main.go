// want: exits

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
		c := make(chan int, len(ts))
		for _, f := range ts {
			go func() { f(); c <- 1 }()
		}
		for range len(ts) {
			<-c
		}
	}
	all(func() {}, func() {}, func() {}, func() {})
	<-ctx.Done()
}
