// want: exits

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
	c := make(chan int, 1)
	f := func() { c <- 1 }
	if len(os.Args) > 5 {
		f = func() {}
	}
	func() { defer f() }()
	<-ctx.Done()
}
