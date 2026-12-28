// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	n := len(os.Args)
	more := func() { n++ }
	res := make(chan int)
	for range n {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	more()
	for range n {
		<-res
	}
}
