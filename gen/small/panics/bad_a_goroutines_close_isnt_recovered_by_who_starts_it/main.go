// want: crashes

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
	c := make(chan int)
	close(c)
	func() { defer func() { _ = recover() }(); go close(c) }()
	<-ctx.Done()
}
