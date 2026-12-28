// want: exits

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
	var cl []func()
	a := make(chan int)
	cl = append(cl, func() { close(a) })
	cl = append(cl, func() { <-a })
	<-ctx.Done()
	for _, c := range cl {
		c()
	}
}
