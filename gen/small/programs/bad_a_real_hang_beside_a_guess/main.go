// want: hangs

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
	go func() {
		select {
		case <-chans[os.Args[0]]:
		case <-ctx.Done():
		}
	}()
	select {}
}
