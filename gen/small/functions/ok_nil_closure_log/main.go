// want: exits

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
	a := make(chan int)
	in := a
	show := func() { log.Print(in == nil) }
	go func() { <-ctx.Done(); close(a) }()
	for in != nil {
		show()
		select {
		case _, ok := <-in:
			if !ok {
				in = nil
			}
		}
	}
}
