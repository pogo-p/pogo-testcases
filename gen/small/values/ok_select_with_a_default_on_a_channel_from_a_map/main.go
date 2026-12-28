// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var chans = map[string]chan int{"a": make(chan int), "b": make(chan int)}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	for ctx.Err() == nil {
		select {
		case <-chans[os.Args[0]]:
		default:
		}
	}
}
