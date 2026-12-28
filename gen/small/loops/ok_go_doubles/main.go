// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 3)
	for i := 1; i < 8; i *= 2 {
		go func() { c <- 1 }()
	}
	<-ctx.Done()
}
